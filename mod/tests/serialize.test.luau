local T = require("vise_test")
local Json = require("evi_json")
local Rng = require("evi_rng")
local World = require("evi_world")
local Persist = require("evi_persist")
local Data = require("evi_data")

T.test("deterministic RNG repeats for the same seed and stays in range", function()
    local a = Rng.new(12345)
    local b = Rng.new(12345)
    for _ = 1, 20 do
        T.equal(Rng.next(a), Rng.next(b))
    end
    local c = Rng.new(999)
    for _ = 1, 100 do
        local v = Rng.int(c, 3, 7)
        T.truthy(v >= 3 and v <= 7)
    end
    local d = Rng.new(7)
    local picked = Rng.pick(d, { "a", "b", "c" })
    T.truthy(picked == "a" or picked == "b" or picked == "c")
end)

T.test("JSON encodes and decodes primitives, arrays and objects", function()
    T.equal(Json.encode(nil), "null")
    T.equal(Json.encode(true), "true")
    T.equal(Json.encode(false), "false")
    T.equal(Json.encode(42), "42")
    T.equal(Json.encode(-7), "-7")
    T.equal(Json.encode("a\"b\\c\nd"), '"a\\"b\\\\c\\nd"')
    T.equal(Json.decode("null"), nil)
    T.equal(Json.decode("true"), true)
    T.equal(Json.decode("-12.5"), -12.5)
    T.equal(Json.decode('"hello \\u0041"'), "hello A")
    local arr = Json.decode('[1,"two",false,[3,4]]')
    T.equal(arr[1], 1)
    T.equal(arr[2], "two")
    T.equal(arr[3], false)
    T.equal(arr[4][2], 4)
    local obj = Json.decode('{"b":2,"a":{"x":[1,2,3]},"s":"ok"}')
    T.equal(obj.b, 2)
    T.equal(obj.a.x[3], 3)
    T.equal(obj.s, "ok")
    T.equal(Json.encode({ b = 2, a = 1 }), '{"a":1,"b":2}')
    T.equal(Json.encode({ 10, 20, 30 }), "[10,20,30]")
end)

T.test("chunked persistence saves, loads and detects corruption", function()
    local store = {}
    local api = {
        get = function(name)
            return store[name]
        end,
        set = function(name, payload)
            if payload == nil then
                store[name] = nil
            else
                store[name] = payload
            end
            return true, nil
        end,
    }
    local text = string.rep("abcdefghij", 900) -- 9000 bytes -> 3 chunks
    local ok, err = Persist.save(api, text)
    T.equal(ok, true)
    T.equal(err, nil)
    T.truthy(store[Persist.BASE_NAME] ~= nil)
    T.truthy(store[Persist.chunk_name(1)] ~= nil)
    T.truthy(store[Persist.chunk_name(3)] ~= nil)
    T.equal(store[Persist.chunk_name(4)], nil)
    local loaded, lerr = Persist.load(api)
    T.equal(lerr, nil)
    T.equal(loaded, text)

    -- Corrupt one chunk: load must refuse.
    store[Persist.chunk_name(2)] = "X" .. string.sub(store[Persist.chunk_name(2)], 2)
    local bad, berr = Persist.load(api)
    T.equal(bad, nil)
    T.equal(berr, "checksum_mismatch")

    -- Missing chunk: load must refuse.
    local store2 = {}
    local api2 = {
        get = function(name) return store2[name] end,
        set = function(name, payload) store2[name] = payload; return true, nil end,
    }
    T.equal(Persist.save(api2, text), true)
    store2[Persist.chunk_name(2)] = nil
    local bad2, berr2 = Persist.load(api2)
    T.equal(bad2, nil)
    T.equal(berr2, "missing_chunk_2")

    -- Truly empty store.
    local store3 = {}
    local api3 = {
        get = function(name) return store3[name] end,
        set = function(name, payload) store3[name] = payload; return true, nil end,
    }
    local e2, e2err = Persist.load(api3)
    T.equal(e2, nil)
    T.equal(e2err, "empty")

    -- Too large for 15 chunks of 3500 bytes.
    local huge = string.rep("z", Persist.MAX_CHUNK_BYTES * Persist.MAX_CHUNKS + 1)
    local hok, herr = Persist.save(api3, huge)
    T.equal(hok, false)
    T.equal(herr, "too_large")
end)

T.test("decoding a save with a stale next_id never overwrites an existing record", function()
    local w = World.new({ seed = 2468, day = 1 })
    local encoded = World.encode(w)
    local lines = string.split(encoded, "\n")
    for i, line in ipairs(lines) do
        if string.sub(line, 1, 5) == "META|" then
            local parts = string.split(line, "|")
            parts[5] = "1"
            lines[i] = table.concat(parts, "|")
        end
    end
    local decoded, err = World.decode(table.concat(lines, "\n"))
    T.equal(err, nil)
    T.truthy(decoded.next_id > 32)
    local old_name = decoded.records["n0001"].name
    local before = #decoded.record_order
    local rec = World.adopt_ambient(decoded, { district_id = "vice_beach", day = decoded.day })
    T.truthy(rec ~= nil)
    T.truthy(rec.id ~= "n0001")
    T.equal(decoded.records["n0001"].name, old_name)
    T.equal(#decoded.record_order, before + 1)
end)

