local S = {}

S.root = '.'

local function readFile(path)
    local file = io.open(path, 'rb')
    if not file then return nil end
    local content = file:read('a')
    file:close()
    return content
end

local Vector = {}
Vector.__index = Vector
Vector.__add = function(a, b) return S.vector3(a.x + b.x, a.y + b.y, a.z + b.z) end
Vector.__sub = function(a, b) return S.vector3(a.x - b.x, a.y - b.y, a.z - b.z) end
Vector.__mul = function(a, b)
    if type(b) == 'number' then return S.vector3(a.x * b, a.y * b, a.z * b) end
    return S.vector3(a * b.x, a * b.y, a * b.z)
end
Vector.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z and a.w == b.w end
Vector.__len = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end
Vector.__tostring = function(a)
    if a.w then return ('vector4(%s, %s, %s, %s)'):format(a.x, a.y, a.z, a.w) end
    return ('vector3(%s, %s, %s)'):format(a.x, a.y, a.z)
end

function S.vector3(x, y, z)
    return setmetatable({ x = x, y = y, z = z }, Vector)
end

function S.vector4(x, y, z, w)
    return setmetatable({ x = x, y = y, z = z, w = w }, Vector)
end

local Promise = {}
Promise.__index = Promise

function Promise:resolve(value)
    if self.state ~= 'pending' then return end
    self.state = 'resolved'
    self.value = value
end

function Promise:reject(err)
    if self.state ~= 'pending' then return end
    self.state = 'rejected'
    self.value = err
end

local function dispatch(side, name, ...)
    local handlers = S.events[side][name]
    if not handlers then return 0 end
    local previous = S.side
    S.side = side
    for _, fn in ipairs(handlers) do
        fn(...)
    end
    S.side = previous
    return #handlers
end

local function resume(thread)
    local ok, ms = coroutine.resume(thread.co)
    if not ok then
        error(ms, 0)
    end
    if coroutine.status(thread.co) == 'dead' then
        thread.done = true
    else
        thread.wake = S.time + (ms or 0)
    end
end

function S.runDue()
    table.sort(S.timers, function(a, b) return a.at < b.at end)
    local due = {}
    local rest = {}
    for _, timer in ipairs(S.timers) do
        if timer.at <= S.time then due[#due + 1] = timer else rest[#rest + 1] = timer end
    end
    S.timers = rest
    for _, timer in ipairs(due) do
        timer.fn()
    end
    local alive = {}
    for _, thread in ipairs(S.threads) do
        if not thread.done and thread.wake <= S.time then
            resume(thread)
        end
        if not thread.done then alive[#alive + 1] = thread end
    end
    S.threads = alive
end

function S.advance(ms)
    local target = S.time + ms
    while true do
        local nextAt = target
        for _, timer in ipairs(S.timers) do
            if timer.at > S.time and timer.at < nextAt then nextAt = timer.at end
        end
        for _, thread in ipairs(S.threads) do
            if not thread.done and thread.wake > S.time and thread.wake < nextAt then nextAt = thread.wake end
        end
        S.time = nextAt
        S.runDue()
        if S.time >= target then break end
    end
end

function S.flush()
    local snapshot = {}
    for i, timer in ipairs(S.timers) do snapshot[i] = timer end
    table.sort(snapshot, function(a, b) return a.at < b.at end)
    for _, timer in ipairs(snapshot) do
        for i, pending in ipairs(S.timers) do
            if pending == timer then
                table.remove(S.timers, i)
                break
            end
        end
        if timer.at > S.time then S.time = timer.at end
        timer.fn()
    end
end

function S.reset()
    S.side = 'client'
    S.time = 1000
    S.timers = {}
    S.threads = {}
    S.events = { client = {}, server = {} }
    S.output = {}
    S.http = {}
    S.convars = {}
    S.resources = {}
    S.files = {}
    S.players = { '1' }
    S.identifiers = {}
    S.coords = {}
    S.names = {}
    S.resourceName = 'test'
    S.source = 1
    S.exports = {}
    S.sessionStarted = true

    fxkit = nil
    source = nil

    GetGameTimer = function() return S.time end
    GetCurrentResourceName = function() return S.resourceName end
    GetInvokingResource = function() return nil end
    IsDuplicityVersion = function() return S.side == 'server' end
    GetConvar = function(name, default)
        local value = S.convars[name]
        if value == nil then return default end
        return tostring(value)
    end
    GetConvarInt = function(name, default)
        local value = S.convars[name]
        if value == nil then return default end
        return math.tointeger(tonumber(value)) or default
    end
    LoadResourceFile = function(resource, path)
        local key = ('%s/%s'):format(resource, path)
        if S.files[key] ~= nil then
            return S.files[key] or nil
        end
        if resource == 'fxkit' then
            return readFile(('%s/%s'):format(S.fxkitRoot, path))
        end
        if resource == 'fx-garage' then
            return readFile(('%s/%s'):format(S.root, path))
        end
        return nil
    end
    GetResourceState = function(name)
        return S.resources[name] or 'missing'
    end
    RegisterNetEvent = function(name, fn)
        if fn then AddEventHandler(name, fn) end
    end
    AddEventHandler = function(name, fn)
        local registry = S.events[S.side]
        registry[name] = registry[name] or {}
        table.insert(registry[name], fn)
    end
    TriggerEvent = function(name, ...)
        local previous = source
        source = S.side == 'server' and S.source or nil
        dispatch(S.side, name, ...)
        source = previous
    end
    TriggerServerEvent = function(name, ...)
        local previous = source
        source = S.source
        dispatch('server', name, ...)
        source = previous
    end
    TriggerClientEvent = function(name, target, ...)
        local previous = source
        source = nil
        S.lastClientEvent = { name = name, target = target, args = table.pack(...) }
        dispatch('client', name, ...)
        source = previous
    end
    TriggerLatentClientEvent = function(name, target, _, ...)
        TriggerClientEvent(name, target, ...)
    end
    CreateThread = function(fn)
        table.insert(S.threads, { co = coroutine.create(fn), wake = S.time })
    end
    Wait = function(ms)
        if coroutine.isyieldable() then
            coroutine.yield(ms or 0)
        else
            S.time = S.time + (ms or 0)
        end
    end
    SetTimeout = function(ms, fn)
        table.insert(S.timers, { at = S.time + ms, fn = fn })
    end
    Citizen = {
        CreateThread = CreateThread,
        Wait = Wait,
        SetTimeout = SetTimeout,
        Await = function(p)
            if p.state == 'pending' then S.flush() end
            if p.state == 'pending' then error('await on pending promise', 0) end
            if p.state == 'rejected' then error(p.value, 0) end
            return p.value
        end,
    }
    promise = {
        new = function()
            return setmetatable({ state = 'pending' }, Promise)
        end,
    }
    json = require('json')
    vector3 = S.vector3
    vector4 = S.vector4
    PerformHttpRequest = function(url, cb, method, data, headers)
        table.insert(S.http, { url = url, method = method, body = data, headers = headers })
        if cb then cb(204, '', {}) end
    end
    GetPlayerName = function(src)
        if S.names[src] ~= nil then return S.names[src] or nil end
        if src == 0 then return 'Local' end
        for _, id in ipairs(S.players) do
            if tonumber(id) == src then return ('Player%s'):format(src) end
        end
        return nil
    end
    GetPlayerIdentifiers = function(src)
        return S.identifiers[src] or { ('license:%s'):format(src) }
    end
    GetPlayers = function() return S.players end
    PlayerId = function() return 0 end
    PlayerPedId = function() return 1 end
    GetPlayerPed = function(src) return src end
    GetEntityCoords = function(ped) return S.coords[ped] or S.vector3(0, 0, 0) end
    NetworkIsSessionStarted = function() return S.sessionStarted end
    GetHashKey = function(s)
        local hash = 0
        for i = 1, #s do hash = (hash * 31 + s:byte(i)) % 2147483647 end
        return hash
    end
    exports = setmetatable({}, {
        __index = function(_, k) return S.exports[k] end,
        __call = function(_, name, fn) S.exported[name] = fn end,
    })
    LocalPlayer = { state = {} }
    RegisterCommand = function(name, fn) S.commands[name] = fn end
    S.extend()
    print = function(...)
        local parts = {}
        for i = 1, select('#', ...) do parts[i] = tostring(select(i, ...)) end
        table.insert(S.output, table.concat(parts, '\t'))
    end
end

function S.loadSide(side)
    S.side = side
    fxkit = nil
    dofile(('%s/import.lua'):format(S.fxkitRoot))
    return fxkit
end

function S.extend()
    S.exported = {}
    S.commands = {}
    S.entities = {}
    S.deleted = {}
    S.nextEntity = 1000

    Config = nil
    Garage = nil
    Schema = nil
    Server = nil
    Db = nil
    MySQL = nil

    joaat = GetHashKey

    local function find(entity)
        for _, data in pairs(S.entities) do
            if data.entity == entity then return data end
        end
        return nil
    end

    NetworkGetEntityFromNetworkId = function(netId)
        local data = S.entities[netId]
        return data and data.entity or 0
    end
    DoesEntityExist = function(entity) return find(entity) ~= nil end
    GetEntityType = function(entity)
        local data = find(entity)
        return data and (data.kind or 2) or 0
    end
    GetVehicleNumberPlateText = function(entity)
        local data = find(entity)
        return data and data.plate or nil
    end
    GetEntityModel = function(entity)
        local data = find(entity)
        return data and GetHashKey(data.model) or 0
    end
    GetVehicleType = function(entity)
        local data = find(entity)
        return data and data.vehicleType or 'automobile'
    end
    GetPedInVehicleSeat = function(entity, seat)
        local data = find(entity)
        if not data then return 0 end
        return seat == -1 and (data.driver or 0) or 0
    end
    NetworkGetEntityOwner = function(entity)
        local data = find(entity)
        return data and data.owner or -1
    end
    GetVehicleBodyHealth = function(entity)
        local data = find(entity)
        return data and data.body or 1000.0
    end
    GetVehicleEngineHealth = function(entity)
        local data = find(entity)
        return data and data.engine or 1000.0
    end
    DeleteEntity = function(entity)
        for netId, data in pairs(S.entities) do
            if data.entity == entity then
                S.entities[netId] = nil
                S.deleted[#S.deleted + 1] = entity
            end
        end
    end
    GetAllVehicles = function()
        local list = {}
        for _, data in pairs(S.entities) do
            list[#list + 1] = data.entity
        end
        table.sort(list)
        return list
    end
    local baseCoords = GetEntityCoords
    GetEntityCoords = function(entity)
        local data = find(entity)
        if data then return data.coords end
        return baseCoords(entity)
    end
end

function S.spawnEntity(netId, data)
    S.nextEntity = S.nextEntity + 1
    data.entity = S.nextEntity
    data.coords = data.coords or S.vector3(0, 0, 0)
    S.entities[netId] = data
    return data.entity
end

function S.fakeDb()
    local db = { rows = {}, logs = {}, parked = {} }

    local function clone(row)
        local copy = {}
        for k, v in pairs(row) do copy[k] = v end
        return copy
    end

    function db.add(row)
        row.state = row.state or 'stored'
        row.type = row.type or 'car'
        row.props = row.props or '{}'
        db.rows[#db.rows + 1] = row
        return row
    end

    function db.find(plate)
        for _, row in ipairs(db.rows) do
            if row.plate == plate then return row end
        end
        return nil
    end

    function db.migrate() return 0 end

    function db.getVehicles(owner)
        local result = {}
        for _, row in ipairs(db.rows) do
            if row.owner == owner then result[#result + 1] = clone(row) end
        end
        return result
    end

    function db.getVehicle(plate)
        local row = db.find(plate)
        return row and clone(row) or nil
    end

    function db.getVehiclesByState(state)
        local result = {}
        for _, row in ipairs(db.rows) do
            if row.state == state then result[#result + 1] = clone(row) end
        end
        return result
    end

    function db.plateExists(plate)
        return db.find(plate) ~= nil
    end

    function db.insertVehicle(row)
        row.props = json.encode(row.props or {})
        db.add(row)
        return #db.rows
    end

    function db.setState(plate, state, garage, reason)
        local row = db.find(plate)
        if not row then return 0 end
        row.state, row.garage, row.impound_reason = state, garage, reason
        return 1
    end

    function db.storeVehicle(plate, state, garage, props, vehicleType, reason)
        local row = db.find(plate)
        if not row then return 0 end
        row.state, row.garage, row.impound_reason = state, garage, reason
        row.props = json.encode(props)
        row.type = vehicleType
        row.fuel, row.body, row.engine = props.fuel, props.bodyHealth, props.engineHealth
        return 1
    end

    function db.park(plate, garage, body, engine)
        db.parked[#db.parked + 1] = { plate = plate, garage = garage, body = body, engine = engine }
        db.setState(plate, 'stored', garage, nil)
    end

    function db.setNickname(plate, nickname)
        local row = db.find(plate)
        if row then row.nickname = nickname end
        return row and 1 or 0
    end

    function db.setOwner(plate, owner)
        local row = db.find(plate)
        if row then row.owner = owner end
        return row and 1 or 0
    end

    function db.deleteVehicle(plate)
        for i, row in ipairs(db.rows) do
            if row.plate == plate then
                table.remove(db.rows, i)
                return 1
            end
        end
        return 0
    end

    function db.log(owner, plate, action, actor, details)
        db.logs[#db.logs + 1] = { owner = owner, plate = plate, action = action, actor = actor, details = details }
    end

    return db
end

function S.fakeMySQL()
    local sql = { queries = {}, transactions = {}, applied = {} }
    local function record(query, params)
        sql.queries[#sql.queries + 1] = { query = query, params = params }
    end
    local function awaitable(fn)
        return setmetatable({ await = fn }, { __call = function(_, ...) return fn(...) end })
    end
    sql.query = awaitable(function(query, params)
        record(query, params)
        if query:find('SELECT name FROM fx_garage_migrations', 1, true) then
            local rows = {}
            for name in pairs(sql.applied) do rows[#rows + 1] = { name = name } end
            return rows
        end
        return {}
    end)
    sql.single = awaitable(function(query, params) record(query, params) return nil end)
    sql.scalar = awaitable(function(query, params) record(query, params) return nil end)
    sql.insert = awaitable(function(query, params) record(query, params) return 1 end)
    sql.update = awaitable(function(query, params) record(query, params) return 1 end)
    sql.transaction = awaitable(function(queries)
        sql.transactions[#sql.transactions + 1] = queries
        if sql.failNext then
            sql.failNext = false
            return false
        end
        for _, entry in ipairs(queries) do
            if entry.query:find('INSERT INTO fx_garage_migrations', 1, true) then
                sql.applied[entry.values[1]] = true
            end
        end
        return true
    end)
    return sql
end

function S.loadResource(side, opts)
    opts = opts or {}
    S.resourceName = 'fx-garage'
    local fx = S.loadSide(side)
    dofile(('%s/config.lua'):format(S.root))
    dofile(('%s/shared/garage.lua'):format(S.root))
    dofile(('%s/shared/schema.lua'):format(S.root))
    if opts.config then opts.config(Config) end
    if side == 'server' then
        dofile(('%s/server/validation.lua'):format(S.root))
        if opts.db == 'real' then
            MySQL = opts.mysql or S.fakeMySQL()
            dofile(('%s/server/db.lua'):format(S.root))
        else
            Db = S.fakeDb()
        end
        if opts.main ~= false then
            dofile(('%s/server/main.lua'):format(S.root))
            S.advance(0)
        end
    end
    return fx
end

function S.load()
    return S.loadSide(S.side)
end

function S.bind(side, tbl)
    return setmetatable({}, {
        __index = function(_, key)
            local value = tbl[key]
            if type(value) ~= 'function' then return value end
            return function(...)
                local previous = S.side
                S.side = side
                local results = table.pack(pcall(value, ...))
                S.side = previous
                if not results[1] then error(results[2], 0) end
                return table.unpack(results, 2, results.n)
            end
        end,
        __newindex = function(_, key, value)
            tbl[key] = value
        end,
    })
end

function S.printed(pattern)
    for _, line in ipairs(S.output) do
        if line:find(pattern) then return true end
    end
    return false
end

return S
