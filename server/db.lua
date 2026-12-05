Db = {}

local log = fxkit.log.child('db')

function Db.splitStatements(sql)
    local statements = {}
    for chunk in sql:gmatch('[^;]+') do
        local trimmed = chunk:gsub('^%s+', ''):gsub('%s+$', '')
        if trimmed ~= '' then
            statements[#statements + 1] = trimmed
        end
    end
    return statements
end

function Db.readMigrations()
    local raw = LoadResourceFile(GetCurrentResourceName(), 'sql/migrations/index.json')
    if not raw then
        error('sql/migrations/index.json is missing', 0)
    end
    local names = json.decode(raw)
    if type(names) ~= 'table' then
        error('sql/migrations/index.json must be a json array of file names', 0)
    end
    local migrations = {}
    for _, name in ipairs(names) do
        local sql = LoadResourceFile(GetCurrentResourceName(), ('sql/migrations/%s'):format(name))
        if not sql then
            error(('migration %s is listed but missing'):format(name), 0)
        end
        migrations[#migrations + 1] = { name = name, statements = Db.splitStatements(sql) }
    end
    return migrations
end

function Db.migrate()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS fx_garage_migrations (
            name VARCHAR(128) NOT NULL,
            applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (name)
        )
    ]])
    local applied = {}
    for _, row in ipairs(MySQL.query.await('SELECT name FROM fx_garage_migrations') or {}) do
        applied[row.name] = true
    end
    local count = 0
    for _, migration in ipairs(Db.readMigrations()) do
        if not applied[migration.name] then
            local queries = {}
            for i, statement in ipairs(migration.statements) do
                queries[i] = { query = statement }
            end
            queries[#queries + 1] = { query = 'INSERT INTO fx_garage_migrations (name) VALUES (?)', values = { migration.name } }
            local ok = MySQL.transaction.await(queries)
            if not ok then
                error(('migration %s failed'):format(migration.name), 0)
            end
            log.info('applied migration %s', migration.name)
            count = count + 1
        end
    end
    return count
end

function Db.getVehicles(owner)
    return MySQL.query.await('SELECT * FROM fx_garage_vehicles WHERE owner = ? ORDER BY created_at', { owner }) or {}
end

function Db.getVehicle(plate)
    return MySQL.single.await('SELECT * FROM fx_garage_vehicles WHERE plate = ?', { plate })
end

function Db.getVehiclesByState(state)
    return MySQL.query.await('SELECT * FROM fx_garage_vehicles WHERE state = ?', { state }) or {}
end

function Db.plateExists(plate)
    return MySQL.scalar.await('SELECT 1 FROM fx_garage_vehicles WHERE plate = ?', { plate }) ~= nil
end

function Db.insertVehicle(row)
    return MySQL.insert.await(
        'INSERT INTO fx_garage_vehicles (owner, plate, model, type, nickname, garage, state, props) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { row.owner, row.plate, row.model, row.type or 'car', row.nickname, row.garage, row.state or 'stored', json.encode(row.props or {}) }
    )
end

function Db.setState(plate, state, garage, reason)
    return MySQL.update.await(
        'UPDATE fx_garage_vehicles SET state = ?, garage = ?, impound_reason = ? WHERE plate = ?',
        { state, garage, reason, plate }
    )
end

function Db.storeVehicle(plate, state, garage, props, vehicleType, reason)
    return MySQL.update.await(
        'UPDATE fx_garage_vehicles SET state = ?, garage = ?, props = ?, type = ?, fuel = ?, body = ?, engine = ?, impound_reason = ? WHERE plate = ?',
        { state, garage, json.encode(props), vehicleType, props.fuel or 100, props.bodyHealth or 1000, props.engineHealth or 1000, reason, plate }
    )
end

function Db.park(plate, garage, body, engine)
    if body and engine then
        MySQL.update('UPDATE fx_garage_vehicles SET state = ?, garage = ?, body = ?, engine = ? WHERE plate = ?', { 'stored', garage, body, engine, plate })
    else
        MySQL.update('UPDATE fx_garage_vehicles SET state = ?, garage = ? WHERE plate = ?', { 'stored', garage, plate })
    end
end

function Db.setNickname(plate, nickname)
    return MySQL.update.await('UPDATE fx_garage_vehicles SET nickname = ? WHERE plate = ?', { nickname, plate })
end

function Db.setOwner(plate, owner)
    return MySQL.update.await('UPDATE fx_garage_vehicles SET owner = ? WHERE plate = ?', { owner, plate })
end

function Db.deleteVehicle(plate)
    return MySQL.update.await('DELETE FROM fx_garage_vehicles WHERE plate = ?', { plate })
end

function Db.log(owner, plate, action, actor, details)
    MySQL.insert('INSERT INTO fx_garage_logs (owner, plate, action, actor, details) VALUES (?, ?, ?, ?, ?)', {
        owner, plate, action, actor, json.encode(details or {}),
    })
end
