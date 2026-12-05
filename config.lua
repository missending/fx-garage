Config = {
    Debug = false,
    Locale = 'en',

    OpenControl = 38,
    MaxRetrieveDistance = 15.0,
    SpawnClearRadius = 3.0,
    StoreCooldownMs = 3000,
    RetrieveCooldownMs = 3000,
    RetrieveDurationMs = 2500,
    WarpIntoVehicle = true,

    ImpoundFee = 500,
    FeeAccount = 'bank',
    ImpoundJobs = { 'police' },
    ImpoundMinGrade = 2,
    ImpoundRange = 10.0,

    SaveDamage = true,
    PersistOnStop = true,
    SharedPublicGarages = false,
    Webhook = '',

    Blips = true,
    Marker = {
        type = 36,
        color = { r = 79, g = 140, b = 255, a = 120 },
        scale = 0.6,
    },

    Garages = {
        {
            id = 'legion',
            label = 'Legion Square',
            type = 'public',
            coords = vector3(215.9, -809.5, 30.7),
            radius = 10.0,
            vehicleTypes = { 'car', 'motorcycle' },
            spawnPoints = {
                vector4(229.7, -800.1, 30.5, 158.0),
                vector4(226.5, -797.9, 30.5, 158.0),
                vector4(222.9, -795.4, 30.5, 158.0),
            },
            blip = { sprite = 357, color = 3, scale = 0.7 },
        },
        {
            id = 'pillbox',
            label = 'Pillbox Hill',
            type = 'public',
            coords = vector3(275.4, -345.0, 44.9),
            radius = 10.0,
            vehicleTypes = { 'car', 'motorcycle', 'cycle' },
            spawnPoints = {
                vector4(284.1, -340.4, 44.9, 70.0),
                vector4(282.4, -336.4, 44.9, 70.0),
            },
            blip = { sprite = 357, color = 3, scale = 0.7 },
        },
        {
            id = 'mrpd',
            label = 'Mission Row PD',
            type = 'job',
            job = 'police',
            minGrade = 0,
            coords = vector3(452.5, -1017.6, 28.4),
            radius = 12.0,
            vehicleTypes = { 'car', 'motorcycle' },
            spawnPoints = {
                vector4(438.4, -1018.3, 28.6, 90.0),
                vector4(438.4, -1022.3, 28.6, 90.0),
                vector4(438.4, -1026.3, 28.6, 90.0),
            },
            blip = { sprite = 357, color = 29, scale = 0.7 },
        },
        {
            id = 'impound',
            label = 'Impound Lot',
            type = 'impound',
            coords = vector3(409.0, -1623.1, 29.3),
            radius = 12.0,
            vehicleTypes = { 'car', 'motorcycle', 'cycle', 'boat', 'aircraft' },
            spawnPoints = {
                vector4(401.7, -1631.9, 29.3, 230.0),
                vector4(404.9, -1636.1, 29.3, 230.0),
            },
            blip = { sprite = 68, color = 1, scale = 0.7 },
        },
    },
}
