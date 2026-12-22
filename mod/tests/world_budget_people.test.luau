local T = require("vise_test")
local World = require("evi_world")
local Persist = require("evi_persist")
local Data = require("evi_data")

T.test("a full people registry stays inside the VISE story-save chunk budget", function()
    local w = World.new({ seed = 779, day = 1 })
    for i = 1, Data.MAX_PEOPLE do
        local person = World.make_person(w, 500 + i, { district_id = Data.DISTRICTS[(i % #Data.DISTRICTS) + 1].id })
        local p = World.register_person(w, person, 1)
        World.greet_person(w, p.id, 1)
        World.antagonize_person(w, p.id, 1)
    end
    World.advance_day(w)
    local text = World.encode(w)
    local chunks = Persist.split(text, Persist.MAX_CHUNK_BYTES)
    T.truthy(#chunks <= Persist.MAX_CHUNKS, string.format("world with people is %d bytes, %d chunks (limit %d)", #text, #chunks, Persist.MAX_CHUNKS))
    T.truthy(string.find(text, "\nPERSON|", 1, true) ~= nil)
end)
