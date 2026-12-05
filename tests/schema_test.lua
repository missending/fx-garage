describe('config schema', function()
    local function load()
        local fx = S.loadResource('server', { main = false })
        return fx
    end

    it('accepts the shipped config', function()
        local fx = load()
        local ok, errors = fx.config.validate(Config, Schema)
        expect(errors).toEqual({})
        expect(ok).toBeTruthy()
    end)

    it('applies defaults', function()
        local fx = load()
        Config.Marker = nil
        Config.Garages[1].minGrade = nil
        Config.Garages[1].radius = nil
        fx.config.apply(Config, Schema)
        expect(Config.Marker.type).toBe(36)
        expect(Config.Garages[1].minGrade).toBe(0)
        expect(Config.Garages[1].radius).toBe(10.0)
    end)

    it('rejects bad garage definitions with readable paths', function()
        local fx = load()
        Config.Garages[1].type = 'private'
        Config.Garages[2].spawnPoints = {}
        Config.Garages[3].job = nil
        Config.Garages[4].vehicleTypes = { 'car', 'tank' }
        Config.Garages[1].coords = 'nowhere'
        local ok, errors = fx.config.validate(Config, Schema)
        expect(ok).toBeFalsy()
        expect(errors).toContain('Garages[1].type: expected one of [public, job, impound], got private')
        expect(errors).toContain('Garages[2].spawnPoints: must be at least 1, got 0')
        expect(errors).toContain('Garages[3]: job garages need a job name')
        expect(errors).toContain('Garages[4].vehicleTypes[2]: expected one of [car, motorcycle, cycle, boat, aircraft], got tank')
        expect(errors).toContain('Garages[1].coords: expected vector3, got string')
    end)

    it('rejects duplicate ids and a missing impound lot', function()
        local fx = load()
        Config.Garages[2].id = 'legion'
        local _, errors = fx.config.validate(Config, Schema)
        expect(errors).toContain('Garages: duplicate garage id "legion"')
        Config.Garages[2].id = 'pillbox'
        Config.Garages[4].type = 'public'
        _, errors = fx.config.validate(Config, Schema)
        expect(errors).toContain('Garages: at least one garage of type impound is required')
    end)

    it('validates top level values', function()
        local fx = load()
        Config.ImpoundFee = -1
        Config.FeeAccount = 'crypto'
        Config.Locale = 'english!'
        Config.ImpoundJobs = { '' }
        local _, errors = fx.config.validate(Config, Schema)
        expect(errors).toContain('ImpoundFee: must be at least 0, got -1')
        expect(errors).toContain('FeeAccount: expected one of [cash, bank], got crypto')
        expect(errors).toContain('ImpoundJobs[1]: must be at least 1, got 0')
        expect(#errors >= 4).toBeTruthy()
    end)

    it('refuses to start the server side with an invalid config', function()
        expect(function()
            S.loadResource('server', {
                main = false,
                config = function(cfg) cfg.Garages = {} end,
            })
        end).toThrow('fx-garage refused to start')
        expect(S.printed('Garages: must be at least 1')).toBeTruthy()
    end)
end)
