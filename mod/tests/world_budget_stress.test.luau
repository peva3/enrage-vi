local T = require("vise_test")
local World = require("evi_world")
local Persist = require("evi_persist")
local Data = require("evi_data")

T.test("worst-case world stays inside VISE save budget", function()
    local w = World.new({ seed = 778, day = 1 })
    for i = 1, 16 do
        local r = World.adopt_ambient(w, { district_id = Data.DISTRICTS[(i % #Data.DISTRICTS) + 1].id, day = 1 })
        if r ~= nil then
            r.temper = "Drifter"
            for _ = 1, 12 do
                World.apply_deed(w, { kind = "assault", target_id = r.id, day = 1 })
            end
            for _ = 1, 8 do
                World.add_wound(w, r.id, "player", 1)
            end
            World.add_relation(w, r.id, w.record_order[1], "friend", 0.5)
        end
    end
    World.advance_day(w)
    local text = World.encode(w)
    local chunks = Persist.split(text, Persist.MAX_CHUNK_BYTES)
    T.truthy(#chunks <= Persist.MAX_CHUNKS, string.format("stress world is %d bytes, %d chunks (limit %d)", #text, #chunks, Persist.MAX_CHUNKS))
end)
