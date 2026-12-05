Garage = {}

local classTypes = {
    [8] = 'motorcycle',
    [13] = 'cycle',
    [14] = 'boat',
    [15] = 'aircraft',
    [16] = 'aircraft',
    [21] = 'train',
}

local serverTypes = {
    bike = 'motorcycle',
    bicycle = 'cycle',
    boat = 'boat',
    submarine = 'boat',
    heli = 'aircraft',
    plane = 'aircraft',
    blimp = 'aircraft',
    train = 'train',
}

local plateCharset = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789'
local lookup

function Garage.vehicleType(class)
    return classTypes[class] or 'car'
end

function Garage.typeFromServer(kind)
    return serverTypes[kind] or 'car'
end

function Garage.normalizePlate(plate)
    if type(plate) ~= 'string' then return nil end
    plate = plate:upper():gsub('^%s+', ''):gsub('%s+$', '')
    if plate == '' or #plate > 8 then return nil end
    return plate
end

function Garage.byId(id)
    if not lookup then
        lookup = {}
        for _, garage in ipairs(Config.Garages) do
            lookup[garage.id] = garage
        end
    end
    return lookup[id]
end

function Garage.resetLookup()
    lookup = nil
end

function Garage.canUse(garage, job)
    if garage.type ~= 'job' then return true end
    if type(job) ~= 'table' then return false end
    return job.name == garage.job and (job.grade or 0) >= (garage.minGrade or 0)
end

function Garage.canImpound(job)
    if type(job) ~= 'table' then return false end
    for _, name in ipairs(Config.ImpoundJobs) do
        if name == job.name then
            return (job.grade or 0) >= Config.ImpoundMinGrade
        end
    end
    return false
end

function Garage.allowsType(garage, vehicleType)
    for _, allowed in ipairs(garage.vehicleTypes) do
        if allowed == vehicleType then return true end
    end
    return false
end

function Garage.pickSpawnPoint(points, occupied, minDistance)
    minDistance = minDistance or Config.SpawnClearRadius
    for _, point in ipairs(points) do
        local free = true
        for _, coords in ipairs(occupied) do
            local dx = coords.x - point.x
            local dy = coords.y - point.y
            local dz = coords.z - point.z
            if dx * dx + dy * dy + dz * dz < minDistance * minDistance then
                free = false
                break
            end
        end
        if free then return point end
    end
    return nil
end

function Garage.retrieveFee(vehicle)
    if vehicle.state == 'impounded' then
        return Config.ImpoundFee
    end
    return 0
end

function Garage.firstOfType(kind)
    for _, garage in ipairs(Config.Garages) do
        if garage.type == kind then return garage end
    end
    return nil
end

function Garage.generatePlate(exists)
    for _ = 1, 50 do
        local plate = fxkit.string.random(3, plateCharset:sub(1, 24)) .. ' ' .. fxkit.string.random(4, plateCharset:sub(25))
        if not exists or not exists(plate) then
            return plate
        end
    end
    error('could not generate a unique plate')
end

function Garage.visibleIn(vehicle, garage)
    if garage.type == 'impound' then
        return vehicle.state == 'impounded'
    end
    if vehicle.state == 'out' then
        return true
    end
    if vehicle.state ~= 'stored' then
        return false
    end
    if garage.type == 'public' and Config.SharedPublicGarages then
        local stored = Garage.byId(vehicle.garage)
        return stored == nil or stored.type == 'public'
    end
    return vehicle.garage == garage.id
end

function Garage.describe(row)
    return {
        plate = row.plate,
        model = row.model,
        nickname = row.nickname,
        state = row.state,
        garage = row.garage,
        fuel = math.floor((row.fuel or 100) + 0.5),
        body = math.floor((row.body or 1000) / 10 + 0.5),
        engine = math.floor((row.engine or 1000) / 10 + 0.5),
        impoundReason = row.impound_reason,
    }
end
