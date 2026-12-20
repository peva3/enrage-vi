local T = require("vise_test")
local Json = require("evi_json")
local Rng = require("evi_rng")
local World = require("evi_world")
local Persist = require("evi_persist")
local Data = require("evi_data")

T.test("a real world fits in VISE story-save chunk budget", function()
    local w = World.new({ seed = 777, day = 1 })
    for i = 1, 10 do
        local r = World.adopt_ambient(w, { district_id = Data.DISTRICTS[(i % #Data.DISTRICTS) + 1].id, day = 1 })
        r.temper = "Drifter"
        World.apply_deed(w, { kind = "assault", target_id = r.id, day = 1 })
        World.apply_deed(w, { kind = "assault", target_id = r.id, day = 1 })
        World.apply_deed(w, { kind = "assault", target_id = r.id, day = 1 })
    end
    World.advance_day(w)
    local text = World.encode(w)
    local chunks = Persist.split(text, Persist.MAX_CHUNK_BYTES)
    T.truthy(#chunks <= Persist.MAX_CHUNKS, string.format("world is %d bytes, %d chunks (limit %d)", #text, #chunks, Persist.MAX_CHUNKS))
    local store = {}
    local api = {
        get = function(name) return store[name] end,
        set = function(name, payload) store[name] = payload; return true, nil end,
    }
    local ok, err = Persist.save(api, text)
    T.equal(ok, true)
    T.equal(err, nil)
    local loaded, lerr = Persist.load(api)
    T.equal(lerr, nil)
    T.equal(loaded, text)
end)

