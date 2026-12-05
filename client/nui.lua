Nui = {}

local isOpen = false
local strings

local function send(action, data)
    SendNUIMessage({ action = action, data = data })
end

function Nui.strings()
    if strings then return strings end
    local raw = LoadResourceFile(GetCurrentResourceName(), ('locales/%s.json'):format(Config.Locale))
    local ok, data = pcall(json.decode, raw or '')
    strings = ok and type(data) == 'table' and data.ui or {}
    return strings
end

function Nui.isOpen()
    return isOpen
end

function Nui.open(result, inVehicle)
    isOpen = true
    SetNuiFocus(true, true)
    send('garage:open', {
        garage = result.garage,
        vehicles = result.vehicles,
        canImpound = result.canImpound == true,
        fee = result.fee,
        inVehicle = inVehicle == true,
        strings = Nui.strings(),
    })
end

function Nui.update(result, inVehicle)
    if not isOpen then return end
    send('garage:update', {
        vehicles = result.vehicles,
        canImpound = result.canImpound == true,
        inVehicle = inVehicle == true,
    })
end

function Nui.close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    send('garage:close', {})
end

function Nui.notify(message, kind)
    send('nk:notify', { message = message, type = kind or 'info', duration = 4000 })
end

function Nui.progress(label, duration)
    send('garage:progress', { label = label, duration = duration })
end

local function respond(cb, result)
    if type(result) ~= 'table' then
        result = { ok = false, error = 'internal' }
    end
    if not result.ok then
        result.message = Client.errorMessage(result)
    end
    cb(result)
end

RegisterNUICallback('close', function(_, cb)
    Client.close()
    cb({ ok = true })
end)

RegisterNUICallback('retrieve', function(data, cb)
    respond(cb, Client.retrieve(data and data.plate))
end)

RegisterNUICallback('store', function(_, cb)
    respond(cb, Client.store())
end)

RegisterNUICallback('rename', function(data, cb)
    respond(cb, Client.rename(data and data.plate, data and data.nickname))
end)

RegisterNUICallback('transfer', function(data, cb)
    respond(cb, Client.transfer(data and data.plate, data and data.target))
end)

RegisterNUICallback('impound', function(data, cb)
    respond(cb, Client.impound(data and data.reason))
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    SetNuiFocus(false, false)
end)
