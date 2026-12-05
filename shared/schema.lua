local vehicleTypes = { 'car', 'motorcycle', 'cycle', 'boat', 'aircraft' }

local garageSchema = {
    type = 'table',
    fields = {
        id = { type = 'string', min = 1, max = 64, pattern = '^[%w_%-]+$' },
        label = { type = 'string', min = 1, max = 64 },
        type = { type = 'string', enum = { 'public', 'job', 'impound' } },
        job = { type = 'string', required = false },
        minGrade = { type = 'integer', min = 0, default = 0 },
        coords = { type = 'vector3' },
        radius = { type = 'number', min = 1, default = 10.0 },
        vehicleTypes = { type = 'table', min = 1, items = { type = 'string', enum = vehicleTypes } },
        spawnPoints = { type = 'table', min = 1, items = { type = 'vector4' } },
        blip = {
            type = 'table',
            required = false,
            fields = {
                sprite = { type = 'integer', min = 0 },
                color = { type = 'integer', min = 0 },
                scale = { type = 'number', min = 0.1, default = 0.7 },
            },
        },
    },
    custom = function(garage)
        if garage.type == 'job' and type(garage.job) ~= 'string' then
            return false, 'job garages need a job name'
        end
        return true
    end,
}

Schema = {
    Debug = { type = 'boolean', default = false },
    Locale = { type = 'string', default = 'en', pattern = '^%a%a[%a%-]*$' },
    OpenControl = { type = 'integer', min = 0, default = 38 },
    MaxRetrieveDistance = { type = 'number', min = 1, default = 15.0 },
    SpawnClearRadius = { type = 'number', min = 0.5, default = 3.0 },
    StoreCooldownMs = { type = 'integer', min = 0, default = 3000 },
    RetrieveCooldownMs = { type = 'integer', min = 0, default = 3000 },
    RetrieveDurationMs = { type = 'integer', min = 0, default = 2500 },
    WarpIntoVehicle = { type = 'boolean', default = true },
    ImpoundFee = { type = 'integer', min = 0, default = 500 },
    FeeAccount = { type = 'string', enum = { 'cash', 'bank' }, default = 'bank' },
    ImpoundJobs = { type = 'table', items = { type = 'string', min = 1 }, default = { 'police' } },
    ImpoundMinGrade = { type = 'integer', min = 0, default = 0 },
    ImpoundRange = { type = 'number', min = 1, default = 10.0 },
    SaveDamage = { type = 'boolean', default = true },
    PersistOnStop = { type = 'boolean', default = true },
    SharedPublicGarages = { type = 'boolean', default = false },
    Webhook = { type = 'string', default = '' },
    Blips = { type = 'boolean', default = true },
    Marker = {
        type = 'table',
        fields = {
            type = { type = 'integer', min = 0 },
            color = {
                type = 'table',
                fields = {
                    r = { type = 'integer', min = 0, max = 255 },
                    g = { type = 'integer', min = 0, max = 255 },
                    b = { type = 'integer', min = 0, max = 255 },
                    a = { type = 'integer', min = 0, max = 255 },
                },
            },
            scale = { type = 'number', min = 0.1 },
        },
        default = { type = 36, color = { r = 79, g = 140, b = 255, a = 120 }, scale = 0.6 },
    },
    Garages = {
        type = 'table',
        min = 1,
        items = garageSchema,
        custom = function(garages)
            local seen = {}
            local impound = false
            for _, garage in ipairs(garages) do
                if type(garage) == 'table' and garage.id ~= nil then
                    if seen[garage.id] then
                        return false, ('duplicate garage id "%s"'):format(tostring(garage.id))
                    end
                    seen[garage.id] = true
                end
                if type(garage) == 'table' and garage.type == 'impound' then impound = true end
            end
            if not impound then
                return false, 'at least one garage of type impound is required'
            end
            return true
        end,
    },
}
