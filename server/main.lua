Server = {}

local log = fxkit.log
local t = fxkit.locale.t
local out = {}

local function fail(key, extra)
    local result = { ok = false, error = key }
    if extra then
        for k, v in pairs(extra) do result[k] = v end
    end
    return result
end

local function distance(a, b)
    local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function nearGarage(src, garage)
    local coords = GetEntityCoords(GetPlayerPed(src))
    return distance(coords, garage.coords) <= garage.radius + Config.MaxRetrieveDistance
end

local function access(src, garageId)
    local player = fxkit.framework.getPlayer(src)
    if not player then return nil, fail('no_player') end
    local garage = Garage.byId(garageId)
    if not garage then return nil, fail('unknown_garage') end
    if not nearGarage(src, garage) then return nil, fail('too_far') end
    local job = player:getJob()
    if not Garage.canUse(garage, job) then return nil, fail('no_access') end
    return player, garage, job
end

local function vehicleEntity(netId)
    if type(netId) ~= 'number' then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not entity or entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= 2 then
        return nil
    end
    return entity
end

local function sanitizeProps(props, plate)
    if type(props) ~= 'table' then props = {} end
    props.plate = plate
    local fuel = tonumber(props.fuel) or 100
    props.fuel = math.max(0, math.min(100, fuel))
    return props
end

local function readHealth(entity, props)
    if Config.SaveDamage then
        props.bodyHealth = GetVehicleBodyHealth(entity)
        props.engineHealth = GetVehicleEngineHealth(entity)
    else
        props.bodyHealth = 1000.0
        props.engineHealth = 1000.0
        props.damage = nil
    end
end

local function occupiedCoords(garage)
    local coords = {}
    local limit = garage.radius + 60.0
    for _, vehicle in ipairs(GetAllVehicles()) do
        local pos = GetEntityCoords(vehicle)
        if distance(pos, garage.coords) <= limit then
            coords[#coords + 1] = pos
        end
    end
    return coords
end

function Server.getVehicles(src, garageId)
    local player, garage, job = access(src, garageId)
    if not player then return garage end
    local vehicles = {}
    for _, row in ipairs(Db.getVehicles(player.identifier)) do
        if Garage.visibleIn(row, garage) and Garage.allowsType(garage, row.type or 'car') then
            local info = Garage.describe(row)
            info.type = row.type or 'car'
            info.fee = Garage.retrieveFee(row)
            vehicles[#vehicles + 1] = info
        end
    end
    return {
        ok = true,
        garage = { id = garage.id, label = garage.label, type = garage.type },
        vehicles = vehicles,
        canImpound = garage.type == 'job' and Garage.canImpound(job),
        fee = Config.ImpoundFee,
    }
end

function Server.retrieve(src, garageId, rawPlate)
    local player, garage = access(src, garageId)
    if not player then return garage end
    local plate = Garage.normalizePlate(rawPlate)
    if not plate then return fail('invalid_plate') end
    if fxkit.cooldown.isPlayerActive(src, 'garage:retrieve') then
        return fail('cooldown', { remaining = fxkit.cooldown.playerRemaining(src, 'garage:retrieve') })
    end
    local row = Db.getVehicle(plate)
    if not row or row.owner ~= player.identifier then return fail('not_owner') end
    if row.state == 'out' then return fail('already_out') end
    if not Garage.visibleIn(row, garage) then return fail('not_here') end
    if not Garage.allowsType(garage, row.type or 'car') then return fail('type_not_allowed') end
    local spawn = Garage.pickSpawnPoint(garage.spawnPoints, occupiedCoords(garage))
    if not spawn then return fail('no_space') end
    local fee = Garage.retrieveFee(row)
    if fee > 0 and not player:removeMoney(Config.FeeAccount, fee, 'fx-garage impound release') then
        return fail('no_money', { fee = fee })
    end
    Db.setState(plate, 'out', garage.id, nil)
    fxkit.cooldown.player(src, 'garage:retrieve', Config.RetrieveCooldownMs)
    out[plate] = {
        owner = player.identifier,
        source = src,
        garage = garage.id,
        model = row.model,
        previous = { state = row.state, garage = row.garage, reason = row.impound_reason },
        fee = fee,
    }
    local props = sanitizeProps(json.decode(row.props or '{}'), plate)
    Db.log(player.identifier, plate, 'retrieve', player.identifier, { garage = garage.id, fee = fee })
    log.debug('%s retrieved %s from %s', player.name, plate, garage.id)
    return {
        ok = true,
        plate = plate,
        model = row.model,
        props = props,
        spawn = { x = spawn.x, y = spawn.y, z = spawn.z, w = spawn.w },
        fee = fee,
        duration = Config.RetrieveDurationMs,
    }
end

local function revert(plate, entry)
    Db.setState(plate, entry.previous.state, entry.previous.garage, entry.previous.reason)
    if entry.fee > 0 then
        local player = fxkit.framework.getPlayerByIdentifier(entry.owner)
        if player then player:addMoney(Config.FeeAccount, entry.fee, 'fx-garage refund') end
    end
    out[plate] = nil
end

function Server.confirmSpawn(src, rawPlate, netId)
    local plate = Garage.normalizePlate(rawPlate)
    local entry = plate and out[plate]
    if not entry or entry.source ~= src then return fail('not_pending') end
    if not netId then
        revert(plate, entry)
        return fail('spawn_failed')
    end
    local entity = vehicleEntity(netId)
    if not entity then
        revert(plate, entry)
        return fail('spawn_failed')
    end
    local entityPlate = Garage.normalizePlate(GetVehicleNumberPlateText(entity))
    if entityPlate ~= plate or GetEntityModel(entity) ~= joaat(entry.model) then
        log.warn('%s spawned %s with mismatching plate or model, removing it', GetPlayerName(src), plate)
        DeleteEntity(entity)
        revert(plate, entry)
        return fail('spawn_rejected')
    end
    entry.netId = netId
    return { ok = true }
end

function Server.store(src, garageId, netId, props)
    local player, garage = access(src, garageId)
    if not player then return garage end
    if fxkit.cooldown.isPlayerActive(src, 'garage:store') then
        return fail('cooldown', { remaining = fxkit.cooldown.playerRemaining(src, 'garage:store') })
    end
    local entity = vehicleEntity(netId)
    if not entity then return fail('no_vehicle') end
    local plate = Garage.normalizePlate(GetVehicleNumberPlateText(entity))
    if not plate then return fail('invalid_plate') end
    local row = Db.getVehicle(plate)
    if not row then return fail('not_owned') end
    if row.owner ~= player.identifier then return fail('not_owner') end
    if row.state == 'impounded' then return fail('impounded') end
    if distance(GetEntityCoords(entity), garage.coords) > garage.radius + Config.MaxRetrieveDistance then
        return fail('vehicle_too_far')
    end
    local ped = GetPlayerPed(src)
    if GetPedInVehicleSeat(entity, -1) ~= ped and NetworkGetEntityOwner(entity) ~= src then
        return fail('not_driver')
    end
    local vehicleType = Garage.typeFromServer(GetVehicleType(entity))
    if not Garage.allowsType(garage, vehicleType) then return fail('type_not_allowed') end
    props = sanitizeProps(props, plate)
    readHealth(entity, props)
    Db.storeVehicle(plate, 'stored', garage.id, props, vehicleType, nil)
    DeleteEntity(entity)
    out[plate] = nil
    fxkit.cooldown.player(src, 'garage:store', Config.StoreCooldownMs)
    Db.log(player.identifier, plate, 'store', player.identifier, { garage = garage.id })
    log.debug('%s stored %s in %s', player.name, plate, garage.id)
    return { ok = true, plate = plate }
end

function Server.rename(src, rawPlate, nickname)
    local player = fxkit.framework.getPlayer(src)
    if not player then return fail('no_player') end
    local plate = Garage.normalizePlate(rawPlate)
    if not plate then return fail('invalid_plate') end
    local row = Db.getVehicle(plate)
    if not row or row.owner ~= player.identifier then return fail('not_owner') end
    if type(nickname) ~= 'string' then return fail('invalid_nickname') end
    nickname = fxkit.string.trim(nickname)
    if nickname == '' then
        nickname = nil
    elseif #nickname > 32 or not nickname:match("^[%w%s%-_.']+$") then
        return fail('invalid_nickname')
    end
    Db.setNickname(plate, nickname)
    Db.log(player.identifier, plate, 'rename', player.identifier, { nickname = nickname })
    return { ok = true, plate = plate, nickname = nickname }
end

function Server.transfer(src, rawPlate, targetId)
    local player = fxkit.framework.getPlayer(src)
    if not player then return fail('no_player') end
    local plate = Garage.normalizePlate(rawPlate)
    if not plate then return fail('invalid_plate') end
    targetId = tonumber(targetId)
    if not targetId then return fail('invalid_target') end
    local target = fxkit.framework.getPlayer(math.tointeger(targetId) or -1)
    if not target then return fail('target_offline') end
    if target.identifier == player.identifier then return fail('self_transfer') end
    local row = Db.getVehicle(plate)
    if not row or row.owner ~= player.identifier then return fail('not_owner') end
    if row.state == 'out' then return fail('already_out') end
    if row.state == 'impounded' then return fail('impounded') end
    Db.setOwner(plate, target.identifier)
    Db.log(player.identifier, plate, 'transfer', player.identifier, { to = target.identifier })
    target:notify(t('notify.received', { plate = plate, name = player.name }), 'success')
    log.info('%s transferred %s to %s', player.name, plate, target.name)
    return { ok = true, plate = plate, target = target.name }
end

function Server.impound(src, netId, reason, props)
    local player = fxkit.framework.getPlayer(src)
    if not player then return fail('no_player') end
    if not Garage.canImpound(player:getJob()) then return fail('no_access') end
    local entity = vehicleEntity(netId)
    if not entity then return fail('no_vehicle') end
    if distance(GetEntityCoords(entity), GetEntityCoords(GetPlayerPed(src))) > Config.ImpoundRange then
        return fail('vehicle_too_far')
    end
    local lot = Garage.firstOfType('impound')
    if not lot then return fail('no_impound_lot') end
    if type(reason) ~= 'string' or fxkit.string.trim(reason) == '' then
        reason = t('impound.default_reason')
    end
    reason = fxkit.string.truncate(fxkit.string.trim(reason), 128, '')
    local plate = Garage.normalizePlate(GetVehicleNumberPlateText(entity))
    local row = plate and Db.getVehicle(plate)
    if not row then
        DeleteEntity(entity)
        return { ok = true, owned = false }
    end
    props = sanitizeProps(props, plate)
    readHealth(entity, props)
    Db.storeVehicle(plate, 'impounded', lot.id, props, Garage.typeFromServer(GetVehicleType(entity)), reason)
    DeleteEntity(entity)
    out[plate] = nil
    Db.log(row.owner, plate, 'impound', player.identifier, { reason = reason, lot = lot.id })
    local owner = fxkit.framework.getPlayerByIdentifier(row.owner)
    if owner then
        owner:notify(t('notify.impounded', { plate = plate, reason = reason }), 'warning')
    end
    log.info('%s impounded %s (%s)', player.name, plate, reason)
    return { ok = true, owned = true, plate = plate }
end

function Server.addVehicle(owner, model, opts)
    opts = opts or {}
    if type(owner) ~= 'string' or owner == '' then return nil, 'invalid_owner' end
    if type(model) ~= 'string' or model == '' then return nil, 'invalid_model' end
    local plate = opts.plate and Garage.normalizePlate(opts.plate)
    if opts.plate and not plate then return nil, 'invalid_plate' end
    if plate and Db.plateExists(plate) then return nil, 'plate_taken' end
    plate = plate or Garage.generatePlate(Db.plateExists)
    local garage
    if opts.garage then
        garage = Garage.byId(opts.garage)
    else
        garage = Garage.firstOfType('public')
    end
    if not garage then return nil, 'unknown_garage' end
    Db.insertVehicle({
        owner = owner,
        plate = plate,
        model = model:lower(),
        nickname = opts.nickname,
        garage = garage.id,
        state = 'stored',
        type = opts.type or 'car',
        props = opts.props or { model = joaat(model), plate = plate },
    })
    Db.log(owner, plate, 'add', opts.actor or 'system', { model = model, garage = garage.id })
    return plate
end

function Server.register()
    for _, name in ipairs({ 'getVehicles', 'retrieve', 'confirmSpawn', 'store', 'rename', 'transfer', 'impound' }) do
        local handler = Server[name]
        fxkit.callback.register(('fx-garage:%s'):format(name), function(src, ...)
            local ok, result = pcall(handler, src, ...)
            if not ok then
                log.error('%s failed for %s: %s', name, src, result)
                return fail('internal')
            end
            return result
        end)
    end
end

function Server.park(entry, plate)
    local body, engine
    local entity = entry.netId and NetworkGetEntityFromNetworkId(entry.netId)
    if entity and entity ~= 0 and DoesEntityExist(entity) then
        if Config.SaveDamage then
            body = GetVehicleBodyHealth(entity)
            engine = GetVehicleEngineHealth(entity)
        end
        DeleteEntity(entity)
    end
    Db.park(plate, entry.garage, body, engine)
end

function Server.start()
    local ok, err = pcall(Db.migrate)
    if not ok then
        log.error('database migration failed: %s', err)
        return false
    end
    if Config.PersistOnStop then
        local returned = 0
        for _, row in ipairs(Db.getVehiclesByState('out')) do
            Db.setState(row.plate, 'stored', row.garage or Garage.firstOfType('public').id, nil)
            returned = returned + 1
        end
        if returned > 0 then
            log.info('returned %d vehicle(s) that were out to their garages', returned)
        end
    end
    Server.register()
    log.info('ready with %d garage(s) on %s', #Config.Garages, fxkit.framework.name)
    return true
end

function Server.stop()
    if not Config.PersistOnStop then return end
    for plate, entry in pairs(out) do
        Server.park(entry, plate)
    end
    out = {}
end

function Server.outVehicles()
    return out
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Server.stop()
end)

RegisterCommand('garage:give', function(src, args)
    local targetId = tonumber(args[1])
    local model = args[2]
    if not targetId or not model then
        log.warn('usage: garage:give <server id> <model> [plate]')
        return
    end
    local target = fxkit.framework.getPlayer(math.tointeger(targetId) or -1)
    if not target then
        log.warn('player %s is not online', args[1])
        return
    end
    local plate, err = Server.addVehicle(target.identifier, model, { plate = args[3], actor = src == 0 and 'console' or tostring(src) })
    if not plate then
        log.warn('could not add vehicle: %s', err)
        return
    end
    log.info('added %s (%s) to %s', model, plate, target.name)
    target:notify(t('notify.added', { plate = plate }), 'success')
end, true)

exports('addVehicle', function(owner, model, opts)
    return Server.addVehicle(owner, model, opts)
end)

exports('getVehicles', function(owner)
    local result = {}
    for i, row in ipairs(Db.getVehicles(owner)) do
        result[i] = Garage.describe(row)
    end
    return result
end)

exports('getVehicle', function(plate)
    local row = Db.getVehicle(Garage.normalizePlate(plate) or '')
    return row and Garage.describe(row) or nil
end)

exports('setState', function(plate, state, garageId, reason)
    plate = Garage.normalizePlate(plate)
    if not plate or not Db.getVehicle(plate) then return false end
    if state ~= 'stored' and state ~= 'out' and state ~= 'impounded' then return false end
    Db.setState(plate, state, garageId, reason)
    return true
end)

exports('deleteVehicle', function(plate)
    plate = Garage.normalizePlate(plate)
    if not plate then return false end
    out[plate] = nil
    return Db.deleteVehicle(plate) > 0
end)

CreateThread(Server.start)
