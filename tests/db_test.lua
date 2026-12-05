describe('database', function()
    local function load(mysql)
        S.loadResource('server', { main = false, db = 'real', mysql = mysql })
        return MySQL
    end

    it('splits sql files into statements', function()
        load()
        local statements = Db.splitStatements('CREATE TABLE a (id INT);\n\nCREATE TABLE b (id INT);\n;  \n')
        expect(#statements).toBe(2)
        expect(statements[1]).toBe('CREATE TABLE a (id INT)')
        expect(statements[2]).toBe('CREATE TABLE b (id INT)')
    end)

    it('reads the migration index from the resource', function()
        load()
        local migrations = Db.readMigrations()
        expect(#migrations).toBe(2)
        expect(migrations[1].name).toBe('001_create_vehicles.sql')
        expect(migrations[2].name).toBe('002_create_logs.sql')
        expect(migrations[1].statements[1]).toContain('CREATE TABLE IF NOT EXISTS fx_garage_vehicles')
        expect(migrations[2].statements[1]).toContain('fx_garage_logs')
    end)

    it('fails loudly when a listed migration is missing', function()
        load()
        S.files['fx-garage/sql/migrations/index.json'] = '["001_create_vehicles.sql", "999_missing.sql"]'
        expect(Db.readMigrations).toThrow('999_missing.sql is listed but missing')
        S.files['fx-garage/sql/migrations/index.json'] = false
        expect(Db.readMigrations).toThrow('index.json is missing')
    end)

    it('applies only pending migrations inside transactions', function()
        local sql = load()
        expect(Db.migrate()).toBe(2)
        expect(#sql.transactions).toBe(2)
        expect(sql.queries[1].query).toContain('CREATE TABLE IF NOT EXISTS fx_garage_migrations')
        local first = sql.transactions[1]
        expect(first[#first].query).toBe('INSERT INTO fx_garage_migrations (name) VALUES (?)')
        expect(first[#first].values[1]).toBe('001_create_vehicles.sql')
        expect(S.printed('applied migration 001_create_vehicles.sql')).toBeTruthy()
        expect(Db.migrate()).toBe(0)
        expect(#sql.transactions).toBe(2)
    end)

    it('raises when a migration transaction fails', function()
        local sql = load()
        sql.failNext = true
        expect(Db.migrate).toThrow('migration 001_create_vehicles.sql failed')
    end)

    it('builds the expected queries', function()
        local sql = load()
        Db.insertVehicle({ owner = 'license:1', plate = 'AAA 111', model = 'sultan', garage = 'legion', props = { plate = 'AAA 111' } })
        local insert = sql.queries[#sql.queries]
        expect(insert.query).toContain('INSERT INTO fx_garage_vehicles')
        expect(insert.params[2]).toBe('AAA 111')
        expect(insert.params[4]).toBe('car')
        expect(insert.params[7]).toBe('stored')
        Db.storeVehicle('AAA 111', 'stored', 'legion', { fuel = 42, bodyHealth = 900, engineHealth = 800 }, 'car', nil)
        local store = sql.queries[#sql.queries]
        expect(store.params[5]).toBe(42)
        expect(store.params[6]).toBe(900)
        expect(store.params[9]).toBe('AAA 111')
        Db.park('AAA 111', 'legion', nil, nil)
        expect(sql.queries[#sql.queries].params).toEqual({ 'stored', 'legion', 'AAA 111' })
        Db.park('AAA 111', 'legion', 500, 600)
        expect(sql.queries[#sql.queries].params).toEqual({ 'stored', 'legion', 500, 600, 'AAA 111' })
        expect(Db.plateExists('AAA 111')).toBeFalsy()
        expect(Db.getVehicle('AAA 111')).toBeNil()
        expect(Db.getVehicles('license:1')).toEqual({})
    end)
end)
