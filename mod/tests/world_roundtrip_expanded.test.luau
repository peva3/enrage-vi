local T = require("vise_test")
local World = require("evi_world")

T.test("codec round trips camps, masked flag, wounds and recruit state", function()
    local w = World.new({ seed = 6161, day = 1 })
    local fid = "little_haiti_syndicate"
    local rec = w.records[w.record_order[1]]
    rec.temper = "Drifter"
    rec.hate = 0
    local camp = World.camp_for_faction(w, fid)
    World.reveal_camp(w, camp.id, 1)
    World.raid_camp(w, camp.id, 1)
    World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1, unmasked = true })
    World.set_masked(w, true)
    local r2 = World.faction_leader(w, fid)
    r2.temper = "Drifter"
    r2.hate = 60
    World.recruit_record(w, r2.id, 2)
    local encoded = World.encode(w)
    local decoded, err = World.decode(encoded)
    T.equal(err, nil)
    T.equal(decoded.masked, true)
    T.equal(#decoded.camp_order, 8)
    local dcamp = decoded.camps[camp.id]
    T.truthy(dcamp ~= nil)
    T.equal(dcamp.faction_id, camp.faction_id)
    T.equal(dcamp.discovered, true)
    T.equal(dcamp.last_raid_day, 1)
    T.equal(dcamp.supplies, camp.supplies)
    T.equal(dcamp.treasury, camp.treasury)
    local drec = decoded.records[rec.id]
    T.truthy(drec ~= nil)
    T.equal(#drec.wounds, #rec.wounds)
    T.equal(drec.wounds[1].part, rec.wounds[1].part)
    T.equal(drec.wounds[1].severity, rec.wounds[1].severity)
    T.equal(decoded.records[r2.id].status, "recruited")
    T.equal(#decoded.recruits, 1)
    T.equal(World.encode(decoded), encoded)
end)
