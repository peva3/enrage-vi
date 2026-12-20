local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local function freshWorld(seed)
    return World.new({ seed = seed or 424242, day = 1 })
end

local function find_by_source(world, source, status)
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and r.source == source and (status == nil or r.status == status) then
            return r
        end
    end
    return nil
end

T.test("encounter selection respects district, mission flag, hate, truce and cooldown", function()
    local w = freshWorld(999)
    local fid = "bayfront_outfit"
    local f = w.factions[fid]
    local rec = w.records[f.roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 55
    local ctx = { day = 10, district_id = rec.district_id, in_mission = false }
    -- Only this record is above the threshold in the district.
    T.equal(World.select_encounter(w, ctx), rec.id)
    T.equal(World.select_encounter(w, { day = 10, district_id = "leonida_keys", in_mission = false }), nil)
    T.equal(World.select_encounter(w, { day = 10, district_id = rec.district_id, in_mission = true }), nil)
    T.equal(World.select_encounter(w, { day = 10, district_id = rec.district_id, in_mission = false, encounters_enabled = false }), nil)
    T.truthy(World.begin_encounter(w, rec.id, 10) ~= nil)
    T.equal(World.select_encounter(w, ctx), nil, "only one active encounter")
    -- An unknown outcome is rejected without clearing the active encounter.
    T.equal(World.resolve_encounter(w, "bogus", 10), nil)
    T.truthy(w.active_encounter ~= nil)
    local ev = World.resolve_encounter(w, "survived", 10)
    T.truthy(ev ~= nil)
    T.equal(ev.outcome, "survived")
    T.equal(w.active_encounter, nil)
    T.equal(rec.status, "alive")
    T.truthy(rec.hate >= 60)
    T.equal(#rec.scars, 1)
    T.equal(World.encounter_eligible(w, rec, { day = 10, district_id = rec.district_id }), false)
    T.equal(World.encounter_eligible(w, rec, { day = 12, district_id = rec.district_id }), true)
end)

T.test("encounter outcomes killed, escaped, player_died and aborted update records", function()
    local function setup(seed)
        local w = freshWorld(seed)
        local r = nil
        for _, id in ipairs(w.record_order) do
            if w.records[id].rank == 4 then
                r = w.records[id]
                break
            end
        end
        r.temper = "Drifter"
        r.hate = 50
        World.begin_encounter(w, r.id, 1)
        return w, r
    end
    local wk, rk = setup(1001)
    local ek = World.resolve_encounter(wk, "killed", 1)
    T.equal(ek.outcome, "killed")
    T.equal(rk.status, "dead")
    T.truthy(ek.death ~= nil)

    local ws, rs = setup(1002)
    local es = World.resolve_encounter(ws, "escaped", 1)
    T.equal(es.outcome, "escaped")
    T.equal(rs.status, "alive")
    T.truthy(rs.hate > 50)
    T.equal(#rs.scars, 0)

    local wp, rp = setup(1003)
    local ep = World.resolve_encounter(wp, "player_died", 1)
    T.equal(ep.outcome, "player_died")
    T.equal(rp.status, "alive")
    T.truthy(rp.hate > 50)

    local wa, ra = setup(1004)
    local ha = ra.hate
    local ea = World.resolve_encounter(wa, "aborted", 1)
    T.equal(ea.outcome, "aborted")
    T.equal(ra.hate, ha)
    T.equal(ra.status, "alive")
    T.equal(wa.active_encounter, nil)

    -- A world-side kill (debug/war skirmish) also resolves the active encounter.
    local wk2, rk2 = setup(1005)
    local resolved_before = wk2.stats.encounters_resolved
    World.kill_record(wk2, rk2.id, "faction_war", 1)
    T.equal(wk2.active_encounter, nil)
    T.equal(wk2.stats.encounters_resolved, resolved_before + 1)
end)

