Vehicle = {}

local toggleMods = { [17] = true, [18] = true, [19] = true, [20] = true, [21] = true, [22] = true }
local tyreIndices = { 0, 1, 2, 3, 4, 5, 45, 47 }

local function round(value)
    return math.floor(value * 100 + 0.5) / 100
end

function Vehicle.current()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then return nil, 'not_in_vehicle' end
    if GetPedInVehicleSeat(vehicle, -1) ~= ped then return nil, 'not_driver' end
    return vehicle
end

function Vehicle.closest(coords, radius)
    local best, bestDistance
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        local dist = #(GetEntityCoords(vehicle) - coords)
        if dist <= radius and (not bestDistance or dist < bestDistance) then
            best, bestDistance = vehicle, dist
        end
    end
    return best
end

function Vehicle.type(vehicle)
    return Garage.vehicleType(GetVehicleClass(vehicle))
end

function Vehicle.getProps(vehicle)
    local primary, secondary = GetVehicleColours(vehicle)
    local pearlescent, wheelColor = GetVehicleExtraColours(vehicle)
    local props = {
        model = GetEntityModel(vehicle),
        plate = GetVehicleNumberPlateText(vehicle),
        plateIndex = GetVehicleNumberPlateTextIndex(vehicle),
        color1 = primary,
        color2 = secondary,
        pearlescentColor = pearlescent,
        wheelColor = wheelColor,
        dashboardColor = GetVehicleDashboardColour(vehicle),
        interiorColor = GetVehicleInteriorColour(vehicle),
        wheels = GetVehicleWheelType(vehicle),
        windowTint = GetVehicleWindowTint(vehicle),
        livery = GetVehicleLivery(vehicle),
        fuel = round(GetVehicleFuelLevel(vehicle)),
        engineHealth = round(GetVehicleEngineHealth(vehicle)),
        bodyHealth = round(GetVehicleBodyHealth(vehicle)),
        tankHealth = round(GetVehiclePetrolTankHealth(vehicle)),
        dirtLevel = round(GetVehicleDirtLevel(vehicle)),
        mods = {},
        extras = {},
        neon = {},
    }

    if GetIsVehiclePrimaryColourCustom(vehicle) then
        local r, g, b = GetVehicleCustomPrimaryColour(vehicle)
        props.customPrimary = { r, g, b }
    end
    if GetIsVehicleSecondaryColourCustom(vehicle) then
        local r, g, b = GetVehicleCustomSecondaryColour(vehicle)
        props.customSecondary = { r, g, b }
    end

    for i = 0, 48 do
        if toggleMods[i] then
            props.mods[tostring(i)] = IsToggleModOn(vehicle, i)
        else
            props.mods[tostring(i)] = GetVehicleMod(vehicle, i)
        end
    end

    for i = 0, 14 do
        if DoesExtraExist(vehicle, i) then
            props.extras[tostring(i)] = IsVehicleExtraTurnedOn(vehicle, i)
        end
    end

    for i = 0, 3 do
        props.neon[tostring(i)] = IsVehicleNeonLightEnabled(vehicle, i)
    end
    local nr, ng, nb = GetVehicleNeonLightsColour(vehicle)
    props.neonColor = { nr, ng, nb }
    local sr, sg, sb = GetVehicleTyreSmokeColor(vehicle)
    props.tyreSmokeColor = { sr, sg, sb }
    props.xenonColor = GetVehicleXenonLightsColour(vehicle)

    if Config.SaveDamage then
        local damage = { tyres = {}, doors = {}, windows = {} }
        for _, i in ipairs(tyreIndices) do
            if IsVehicleTyreBurst(vehicle, i, false) then
                damage.tyres[tostring(i)] = true
            end
        end
        for i = 0, 5 do
            if IsVehicleDoorDamaged(vehicle, i) then
                damage.doors[tostring(i)] = true
            end
        end
        for i = 0, 7 do
            if not IsVehicleWindowIntact(vehicle, i) then
                damage.windows[tostring(i)] = true
            end
        end
        props.damage = damage
    end

    return props
end

local function applyDamage(vehicle, damage)
    for key in pairs(damage.tyres or {}) do
        SetVehicleTyreBurst(vehicle, tonumber(key), true, 1000.0)
    end
    for key in pairs(damage.doors or {}) do
        SetVehicleDoorBroken(vehicle, tonumber(key), true)
    end
    for key in pairs(damage.windows or {}) do
        SmashVehicleWindow(vehicle, tonumber(key))
    end
end

function Vehicle.setProps(vehicle, props)
    if type(props) ~= 'table' then return end
    SetVehicleModKit(vehicle, 0)

    if props.plate then SetVehicleNumberPlateText(vehicle, props.plate) end
    if props.plateIndex then SetVehicleNumberPlateTextIndex(vehicle, props.plateIndex) end

    if props.color1 and props.color2 then
        SetVehicleColours(vehicle, props.color1, props.color2)
    end
    if props.pearlescentColor and props.wheelColor then
        SetVehicleExtraColours(vehicle, props.pearlescentColor, props.wheelColor)
    end
    if props.customPrimary then
        SetVehicleCustomPrimaryColour(vehicle, props.customPrimary[1], props.customPrimary[2], props.customPrimary[3])
    end
    if props.customSecondary then
        SetVehicleCustomSecondaryColour(vehicle, props.customSecondary[1], props.customSecondary[2], props.customSecondary[3])
    end
    if props.dashboardColor then SetVehicleDashboardColour(vehicle, props.dashboardColor) end
    if props.interiorColor then SetVehicleInteriorColour(vehicle, props.interiorColor) end

    if props.wheels then SetVehicleWheelType(vehicle, props.wheels) end
    if props.windowTint then SetVehicleWindowTint(vehicle, props.windowTint) end

    for key, value in pairs(props.mods or {}) do
        local index = tonumber(key)
        if index then
            if toggleMods[index] then
                ToggleVehicleMod(vehicle, index, value == true)
            elseif type(value) == 'number' then
                SetVehicleMod(vehicle, index, value, false)
            end
        end
    end

    if props.livery and props.livery >= 0 then SetVehicleLivery(vehicle, props.livery) end

    for key, enabled in pairs(props.extras or {}) do
        local index = tonumber(key)
        if index and DoesExtraExist(vehicle, index) then
            SetVehicleExtra(vehicle, index, not enabled)
        end
    end

    for key, enabled in pairs(props.neon or {}) do
        local index = tonumber(key)
        if index then SetVehicleNeonLightEnabled(vehicle, index, enabled == true) end
    end
    if props.neonColor then
        SetVehicleNeonLightsColour(vehicle, props.neonColor[1], props.neonColor[2], props.neonColor[3])
    end
    if props.tyreSmokeColor then
        SetVehicleTyreSmokeColor(vehicle, props.tyreSmokeColor[1], props.tyreSmokeColor[2], props.tyreSmokeColor[3])
    end
    if props.xenonColor then SetVehicleXenonLightsColour(vehicle, props.xenonColor) end

    if props.fuel then SetVehicleFuelLevel(vehicle, props.fuel + 0.0) end
    if props.engineHealth then SetVehicleEngineHealth(vehicle, props.engineHealth + 0.0) end
    if props.bodyHealth then SetVehicleBodyHealth(vehicle, props.bodyHealth + 0.0) end
    if props.tankHealth then SetVehiclePetrolTankHealth(vehicle, props.tankHealth + 0.0) end
    if props.dirtLevel then SetVehicleDirtLevel(vehicle, props.dirtLevel + 0.0) end

    if Config.SaveDamage and type(props.damage) == 'table' then
        applyDamage(vehicle, props.damage)
    end
end

function Vehicle.spawn(modelName, spawn, props)
    local hash = joaat(modelName)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        return nil, 'invalid_model'
    end
    RequestModel(hash)
    local deadline = GetGameTimer() + 10000
    while not HasModelLoaded(hash) do
        if GetGameTimer() > deadline then
            return nil, 'model_timeout'
        end
        Wait(10)
    end
    local vehicle = CreateVehicle(hash, spawn.x, spawn.y, spawn.z, spawn.w, true, false)
    SetModelAsNoLongerNeeded(hash)
    if vehicle == 0 then
        return nil, 'create_failed'
    end
    SetEntityAsMissionEntity(vehicle, true, true)
    SetVehicleHasBeenOwnedByPlayer(vehicle, true)
    SetVehicleNeedsToBeHotwired(vehicle, false)
    SetVehRadioStation(vehicle, 'OFF')
    Vehicle.setProps(vehicle, props)
    SetVehicleOnGroundProperly(vehicle)
    if Config.WarpIntoVehicle then
        TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)
    end
    local netDeadline = GetGameTimer() + 5000
    while not NetworkGetEntityIsNetworked(vehicle) and GetGameTimer() < netDeadline do
        Wait(0)
    end
    return vehicle, NetworkGetNetworkIdFromEntity(vehicle)
end
