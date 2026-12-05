Client = {}

local t = fxkit.locale.t
local log = fxkit.log
local job = { name = 'unemployed', grade = 0, label = 'Unemployed' }
local blips = {}
local activeGarage
local busy = false

fxkit.locale.load(Config.Locale)

local function fail(key)
    return { ok = false, error = key }
end

function Client.errorMessage(result)
    local key = type(result) == 'table' and result.error or 'internal'
    local vars = {}
    if type(result) == 'table' and result.fee then
        vars.fee = fxkit.string.formatMoney(result.fee)
    end
    return t('error.' .. key, vars)
end

local function notifyError(result)
    Nui.notify(Client.errorMessage(result), 'error')
end

local function call(name, ...)
    local ok, result = pcall(fxkit.callback.await, 'fx-garage:' .. name, ...)
    if not ok then
        log.error('%s: %s', name, result)
        return fail('timeout')
    end
    if type(result) ~= 'table' then
        return fail('internal')
    end
    return result
end

function Client.openGarage(garage)
    if Nui.isOpen() or busy then return end
    local result = call('getVehicles', garage.id)
    if not result.ok then
        notifyError(result)
        return
    end
    activeGarage = garage
    Nui.open(result, Vehicle.current() ~= nil)
end

function Client.refresh()
    if not activeGarage then return end
    local result = call('getVehicles', activeGarage.id)
    if result.ok then
        Nui.update(result, Vehicle.current() ~= nil)
    else
        Client.close()
        notifyError(result)
    end
end

function Client.close()
    activeGarage = nil
    Nui.close()
end

function Client.retrieve(plate)
    if not activeGarage or busy then return fail('internal') end
    local result = call('retrieve', activeGarage.id, plate)
    if not result.ok then return result end
    busy = true
    Client.close()
    CreateThread(function()
        Nui.progress(t('ui.retrieving', { plate = result.plate }), result.duration)
        Wait(result.duration)
        local vehicle, netId = Vehicle.spawn(result.model, result.spawn, result.props)
        if not vehicle then
            log.warn('spawn of %s failed: %s', result.model, netId)
        end
        local confirm = call('confirmSpawn', result.plate, vehicle and netId or false)
        if not vehicle then
            Nui.notify(t('notify.spawn_failed'), 'error')
        elseif not confirm.ok then
            if DoesEntityExist(vehicle) then DeleteEntity(vehicle) end
            notifyError(confirm)
        elseif result.fee > 0 then
            Nui.notify(t('notify.released', { plate = result.plate, fee = fxkit.string.formatMoney(result.fee) }), 'success')
        else
            Nui.notify(t('notify.retrieved', { plate = result.plate }), 'success')
        end
        busy = false
    end)
    return { ok = true }
end

function Client.store()
    if not activeGarage then return fail('unknown_garage') end
    local vehicle, reason = Vehicle.current()
    if not vehicle then return fail(reason) end
    local result = call('store', activeGarage.id, NetworkGetNetworkIdFromEntity(vehicle), Vehicle.getProps(vehicle))
    if not result.ok then return result end
    Client.close()
    Nui.notify(t('notify.stored', { plate = result.plate }), 'success')
    return result
end

function Client.rename(plate, nickname)
    local result = call('rename', plate, nickname)
    if result.ok then
        Nui.notify(t('notify.renamed', { plate = result.plate, nickname = result.nickname or result.plate }), 'success')
        Client.refresh()
    end
    return result
end

function Client.transfer(plate, target)
    local result = call('transfer', plate, target)
    if result.ok then
        Nui.notify(t('notify.transferred', { plate = result.plate, target = result.target }), 'success')
        Client.refresh()
    end
    return result
end

function Client.impound(reason)
    if not activeGarage then return fail('unknown_garage') end
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then
        vehicle = Vehicle.closest(GetEntityCoords(ped), Config.ImpoundRange)
    end
    if not vehicle then return fail('no_nearby_vehicle') end
    local result = call('impound', NetworkGetNetworkIdFromEntity(vehicle), reason, Vehicle.getProps(vehicle))
    if not result.ok then return result end
    Client.close()
    if result.owned then
        Nui.notify(t('notify.impounded_by_you', { plate = result.plate }), 'success')
    else
        Nui.notify(t('notify.impounded_unowned'), 'success')
    end
    return result
end

local function drawMarker(garage)
    local marker = Config.Marker
    DrawMarker(marker.type, garage.coords.x, garage.coords.y, garage.coords.z - 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
        marker.scale, marker.scale, marker.scale, marker.color.r, marker.color.g, marker.color.b, marker.color.a,
        false, true, 2, false, nil, nil, false)
end

local function showHelp(text)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayHelp(0, false, true, -1)
end

local function createZone(garage)
    fxkit.zone.sphere({ coords = garage.coords, radius = garage.radius, name = garage.id, data = garage })
        :onInside(function()
            if Nui.isOpen() or busy then return end
            drawMarker(garage)
            if not Garage.canUse(garage, job) then return end
            showHelp(t('help.open'))
            if IsControlJustReleased(0, Config.OpenControl) then
                Client.openGarage(garage)
            end
        end)
        :onExit(function()
            if activeGarage and activeGarage.id == garage.id then
                Client.close()
            end
        end)
end

local function refreshBlips()
    for _, blip in ipairs(blips) do
        RemoveBlip(blip)
    end
    blips = {}
    if not Config.Blips then return end
    for _, garage in ipairs(Config.Garages) do
        if garage.blip and Garage.canUse(garage, job) then
            local blip = AddBlipForCoord(garage.coords.x, garage.coords.y, garage.coords.z)
            SetBlipSprite(blip, garage.blip.sprite)
            SetBlipColour(blip, garage.blip.color)
            SetBlipScale(blip, garage.blip.scale or 0.7)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(garage.label)
            EndTextCommandSetBlipName(blip)
            blips[#blips + 1] = blip
        end
    end
end

fxkit.framework.onLoaded(function()
    job = fxkit.framework.getPlayerData().job or job
    refreshBlips()
end)

fxkit.framework.onJobUpdate(function(value)
    job = value or job
    refreshBlips()
end)

CreateThread(function()
    for _, garage in ipairs(Config.Garages) do
        createZone(garage)
    end
    refreshBlips()
    log.debug('%d garage zone(s) created', #Config.Garages)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, blip in ipairs(blips) do
        RemoveBlip(blip)
    end
    fxkit.zone.removeAll()
end)
