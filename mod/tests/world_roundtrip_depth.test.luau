local T = require("vise_test")
local World = require("evi_world")

T.test("codec round trips needs/stress/goals, agendas, memorials and encounter squad", function()
    local w = World.new({ seed = 4242, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 80
    rec.need = "respect"
    rec.goal = "own a piece of the district"
    World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1 })
    local victim = World.faction_leader(w, "little_haiti_syndicate")
    World.kill_record(w, victim.id, "player", 2)
    World.declare_war(w, fid, "ambrosia_riders", 2)
    local enc = World.begin_encounter(w, rec.id, 2)
    T.truthy(enc ~= nil and #enc.ally_ids == 2)
    local encoded = World.encode(w)
    local decoded, err = World.decode(encoded)
    T.equal(err, nil)
    local drec = decoded.records[rec.id]
    T.equal(drec.need, "respect")
    T.equal(drec.goal, "own a piece of the district")
    T.equal(drec.stress, rec.stress)
    T.equal(decoded.factions[fid].agenda, w.factions[fid].agenda)
    T.equal(decoded.factions[fid].relations["ambrosia_riders"], -75)
    T.equal(#decoded.memorials, #w.memorials)
    T.equal(decoded.memorials[#decoded.memorials].record_id, victim.id)
    T.equal(decoded.memorials[#decoded.memorials].done, w.memorials[#w.memorials].done)
    T.truthy(decoded.active_encounter ~= nil)
    T.equal(#decoded.active_encounter.ally_ids, #enc.ally_ids)
    T.equal(decoded.active_encounter.ally_ids[1], enc.ally_ids[1])
    T.equal(decoded.active_encounter.ally_ids[2], enc.ally_ids[2])
    T.equal(World.encode(decoded), encoded)
end)
