local script = arg and arg[0] or 'tests/run.lua'
local root = script:gsub('[/\\]?tests[/\\]run%.lua$', '')
if root == '' then root = '.' end

package.path = ('%s/tests/?.lua;%s'):format(root, package.path)

S = require('stubs')
S.root = root
S.fxkitRoot = os.getenv('FXKIT_ROOT') or (root .. '/../fxkit')

local files = { 'garage', 'schema', 'db', 'server' }

local passed, failed = 0, 0
local failures = {}
local currentSuite = ''

local function deepEqual(a, b)
    if a == b then return true end
    if type(a) ~= 'table' or type(b) ~= 'table' then return false end
    for k, v in pairs(a) do
        if not deepEqual(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function dump(value)
    if type(value) ~= 'table' then return tostring(value) end
    local parts = {}
    for k, v in pairs(value) do
        parts[#parts + 1] = ('%s=%s'):format(tostring(k), dump(v))
    end
    table.sort(parts)
    return '{' .. table.concat(parts, ', ') .. '}'
end

local function fail(message)
    error({ expectation = message }, 0)
end

function expect(actual)
    return {
        toBe = function(expected)
            if actual ~= expected then
                fail(('expected %s, got %s'):format(dump(expected), dump(actual)))
            end
        end,
        toEqual = function(expected)
            if not deepEqual(actual, expected) then
                fail(('expected %s to equal %s'):format(dump(actual), dump(expected)))
            end
        end,
        toBeTruthy = function()
            if not actual then fail(('expected truthy, got %s'):format(dump(actual))) end
        end,
        toBeFalsy = function()
            if actual then fail(('expected falsy, got %s'):format(dump(actual))) end
        end,
        toBeNil = function()
            if actual ~= nil then fail(('expected nil, got %s'):format(dump(actual))) end
        end,
        toBeCloseTo = function(expected, epsilon)
            if math.abs(actual - expected) > (epsilon or 0.0001) then
                fail(('expected %s to be close to %s'):format(tostring(actual), tostring(expected)))
            end
        end,
        toContain = function(needle)
            if type(actual) == 'string' then
                if not actual:find(needle, 1, true) then
                    fail(('expected "%s" to contain "%s"'):format(actual, needle))
                end
                return
            end
            for _, v in pairs(actual) do
                if v == needle then return end
            end
            fail(('expected %s to contain %s'):format(dump(actual), dump(needle)))
        end,
        toThrow = function(pattern)
            local ok, err = pcall(actual)
            if ok then fail('expected function to throw') end
            if type(err) == 'table' and err.expectation then error(err, 0) end
            if pattern and not tostring(err):find(pattern, 1, true) then
                fail(('expected error containing "%s", got "%s"'):format(pattern, tostring(err)))
            end
        end,
    }
end

function describe(name, fn)
    currentSuite = name
    fn()
end

function it(name, fn)
    local realPrint = print
    S.reset()
    local ok, err = pcall(fn)
    print = realPrint
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        local message = type(err) == 'table' and err.expectation or tostring(err)
        failures[#failures + 1] = ('%s > %s\n    %s'):format(currentSuite, name, message)
    end
end

for _, name in ipairs(files) do
    local chunk, err = loadfile(('%s/tests/%s_test.lua'):format(root, name))
    if not chunk then
        failed = failed + 1
        failures[#failures + 1] = ('%s: %s'):format(name, err)
    else
        chunk()
    end
end

for _, failure in ipairs(failures) do
    io.write(('FAIL %s\n'):format(failure))
end
io.write(('\n%d passed, %d failed\n'):format(passed, failed))
os.exit(failed > 0 and 1 or 0)
