local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local function soldier(w, fid, idx)
    local ids = w.factions[fid].roster[4]
    return w.records[ids[idx or 1]]
end

T.test("begin_encounter seeds standoff demand, nerve and variant; legacy call keeps approach phase", function()
    local w = World.new({ seed = 9001, day = 1 })
    local rec = soldier(w, "vice_beach_crew")
    rec.temper = "Drifter"
    rec.hate = 50
    local legacy = World.begin_encounter(w, rec.id, 1)
    T.truthy(legacy ~= nil)
    T.equal(legacy.phase, "approach")
    T.equal(legacy.fists_only, false)
    T.truthy(type(legacy.demand_text) == "string" and #legacy.demand_text > 5)
    T.truthy(type(legacy.variant) == "string" and #legacy.variant > 0)
    T.equal(legacy.nerve, 68) -- 50 + floor((50 - 25) * 0.4) + 1 squad ally * 8 = 68
    T.equal(w.stats.standoffs, 0)
    World.cancel_encounter(w)

    rec.hate = 25
    local variant = World.encounter_variant(w, rec, 10)
    local active = World.begin_encounter(w, rec.id, 1, { standoff_seconds = 6.0, hour = 10, player_backup = 0 })
    T.truthy(active ~= nil)
    T.equal(active.phase, "standoff")
    T.equal(active.variant, variant.id)
    T.equal(active.variant_text, variant.text)
    T.truthy(string.find(variant.text, rec.name, 1, true) ~= nil)
    T.equal(w.stats.standoffs, 1)
    T.equal(active.nerve, 50)
    T.equal(World.nerve_state(active.nerve), "waver")
end)

T.test("nerve and morale scale with temper, hate, squad, backup, rank and fists-only; demands follow temper", function()
    local w = World.new({ seed = 9002, day = 1 })
    local rec = soldier(w, "vice_beach_crew")
    rec.temper = "Drifter"
    rec.hate = 25
    T.equal(World.nerve_score(rec, {}), 50)
    rec.temper = "Hothead"
    T.equal(World.nerve_score(rec, {}), 70)
    T.equal(World.nerve_state(70), "hold")
    rec.temper = "Coward"
    T.equal(World.nerve_score(rec, {}), 22)
    T.equal(World.nerve_state(22), "break")
    T.equal(World.nerve_score(rec, { fists_only = true }), 14)
    T.equal(World.nerve_score(rec, { allies = 2 }), 38)
    T.equal(World.nerve_score(rec, { allies = 3 }), 46)
    rec.temper = "Drifter"
    rec.hate = 75
    T.equal(World.nerve_score(rec, {}), 70)
    T.equal(World.nerve_score(rec, { player_backup = 2 }), 54)
    T.equal(World.nerve_score(rec, { player_backup = 1 }), 62)
    rec.rank = 1
    T.equal(World.nerve_score(rec, {}), 80)
    rec.rank = 4
    rec.hate = 25
    rec.temper = "Hothead"
    T.equal(World.nerve_score(rec, { fists_only = true }), 76)

    local greedy = World.standoff_demand(w, { name = "Gus", temper = "Greedy", rank = 3, district_id = "vice_beach" }, 1)
    T.equal(greedy.kind, "toll")
    T.equal(greedy.amount, 45)
    T.truthy(string.find(greedy.text, "$45", 1, true) ~= nil)
    T.equal(World.standoff_demand(w, { name = "Hana", temper = "Hothead", rank = 4, district_id = "vice_beach" }, 0).kind, "fight")
    T.equal(World.standoff_demand(w, { name = "Pia", temper = "Proud", rank = 4, district_id = "vice_beach" }, 0).kind, "apology")
    local coward = World.standoff_demand(w, { name = "Cal", temper = "Coward", rank = 4, district_id = "vice_beach" }, 2)
    T.equal(coward.kind, "warning")
    T.truthy(string.find(coward.text, "2 with them", 1, true) ~= nil)
    local drifter = World.standoff_demand(w, { name = "Dee", temper = "Drifter", rank = 4, district_id = "downtown" }, 0)
    T.truthy(string.find(drifter.text, "Downtown", 1, true) ~= nil)

    T.equal(World.roll_fists_only(w, rec, 0), false)
    T.equal(World.roll_fists_only(w, rec, 1), true)
    T.equal(World.roll_fists_only(w, rec, 0.5), World.roll_fists_only(w, rec, 0.5))
end)

T.test("talk-down, provoke and expiry follow nerve; new outcomes resolve with loot", function()
    local w = World.new({ seed = 9003, day = 1 })
    -- Wavering below Vengeful: talk-down accepted.
    local rec = soldier(w, "vice_beach_crew")
    rec.temper = "Drifter"
    rec.hate = 25
    World.begin_encounter(w, rec.id, 1, { standoff_seconds = 6.0 })
    local talk = World.standoff_talk(w, 1)
    T.truthy(talk ~= nil and talk.accepted == true)
    T.equal(talk.outcome, "talked_down")
    local ev = World.resolve_encounter(w, "talked_down", 1)
    T.truthy(ev ~= nil)
    T.equal(ev.outcome, "talked_down")
    T.truthy(string.find(Presenter.toast_for_event(ev, w), "backed down", 1, true) ~= nil)
    T.equal(rec.hate, 20)
    T.equal(rec.status, "alive")
    T.equal(w.stats.talked_downs, 1)
    T.equal(w.cooldowns[rec.id], 4)

    -- Proud high hate: talk-down refused, standoff becomes a fight.
    local hot = soldier(w, "bayfront_outfit")
    hot.temper = "Proud"
    hot.hate = 60
    World.begin_encounter(w, hot.id, 1, { standoff_seconds = 6.0 })
    local refused = World.standoff_talk(w, 1)
    T.truthy(refused ~= nil and refused.accepted == false)
    T.equal(w.active_encounter.phase, "fight")
    T.equal(World.standoff_provoke(w, 1), nil) -- no longer in standoff
    World.cancel_encounter(w)

    -- Coward breaks immediately: provoke => surrender with crew loot.
    local cow = soldier(w, "little_haiti_syndicate")
    cow.temper = "Coward"
    cow.hate = 25
    local faction = w.factions[cow.faction_id]
    local cash_before = faction.cash
    local product_before = faction.product
    World.begin_encounter(w, cow.id, 1, { standoff_seconds = 6.0 })
    local prov = World.standoff_provoke(w, 1)
    T.truthy(prov ~= nil and prov.outcome == "surrendered")
    local surr = World.resolve_encounter(w, "surrendered", 1)
    T.truthy(surr ~= nil)
    T.equal(surr.loot_cash, math.min(cash_before, 25))
    T.equal(surr.loot_product, math.min(product_before, 1))
    T.equal(faction.cash, cash_before - surr.loot_cash)
    T.equal(faction.product, product_before - surr.loot_product)
    T.equal(cow.status, "alive")
    T.equal(cow.hate, 28) -- threaten 8 * Coward 0.85 * scale 0.5 = 3.4 -> 3
    T.equal(w.stats.surrenders, 1)
    T.equal(w.stats.loot_cash, surr.loot_cash)
    T.truthy(string.find(Presenter.toast_for_event(surr, w), "surrendered", 1, true) ~= nil)

    -- Coward timer expiry backs down; a Drifter escalates to a fight.
    local cow2 = soldier(w, "sunset_cartel")
    cow2.temper = "Coward"
    cow2.hate = 25
    World.begin_encounter(w, cow2.id, 1, { standoff_seconds = 6.0 })
    local exp = World.standoff_expire(w, 1)
    T.equal(exp.outcome, "backed_down")
    local bd = World.resolve_encounter(w, "backed_down", 1)
    T.truthy(bd ~= nil and bd.outcome == "backed_down")
    T.equal(w.stats.talked_downs, 2)
    local drift = soldier(w, "grassrivers_hunters")
    drift.temper = "Drifter"
    drift.hate = 25
    World.begin_encounter(w, drift.id, 1, { standoff_seconds = 6.0 })
    local esc = World.standoff_expire(w, 1)
    T.truthy(esc ~= nil and esc.outcome == nil and esc.escalated == true)
    T.equal(w.active_encounter.phase, "fight")
    World.cancel_encounter(w)
end)

T.test("killed encounters strip aftermath loot from the crew and carry fists-only flag", function()
    local w = World.new({ seed = 9004, day = 1 })
    local leader = w.records[w.factions["keys_smugglers"].roster[1][1]]
    leader.hate = 80
    local faction = w.factions[leader.faction_id]
    local cash_before = faction.cash
    local product_before = faction.product
    World.begin_encounter(w, leader.id, 1, { standoff_seconds = 6.0, fists_only = true })
    T.equal(World.resolve_encounter(w, "nonsense", 1), nil)
    T.truthy(w.active_encounter ~= nil)
    local ev = World.resolve_encounter(w, "killed", 1)
    T.truthy(ev ~= nil)
    T.equal(ev.outcome, "killed")
    T.equal(ev.fists_only, true)
    T.equal(ev.loot_cash, math.min(cash_before, Data.ENCOUNTER_LOOT_CASH_BY_RANK[1]))
    T.equal(ev.loot_product, math.min(product_before, Data.ENCOUNTER_LOOT_PRODUCT_BY_RANK[1]))
    T.equal(faction.cash, cash_before - ev.loot_cash)
    T.equal(faction.product, product_before - ev.loot_product)
    T.equal(leader.status, "dead")
    T.equal(w.stats.loot_cash, ev.loot_cash)
    T.truthy(string.find(Presenter.toast_for_event(ev, w), "You killed", 1, true) ~= nil)
end)

T.test("codec round trips active encounter standoff fields and new stats", function()
    local w = World.new({ seed = 9005, day = 2 })
    local rec = soldier(w, "ambrosia_riders")
    rec.temper = "Hothead"
    rec.hate = 50
    local active = World.begin_encounter(w, rec.id, 2, { standoff_seconds = 6.0, fists_only = true, hour = 10, player_backup = 2 })
    local encoded = World.encode(w)
    local decoded, err = World.decode(encoded)
    T.equal(err, nil)
    T.truthy(decoded ~= nil)
    local act = decoded.active_encounter
    T.truthy(act ~= nil)
    T.equal(act.phase, "standoff")
    T.equal(act.fists_only, true)
    T.equal(act.variant, active.variant)
    T.equal(act.demand_kind, active.demand_kind)
    T.equal(act.demand_text, active.demand_text)
    T.equal(act.nerve, active.nerve)
    T.equal(act.player_backup, 2)
    T.equal(act.ally_ids[1], active.ally_ids[1])
    T.equal(decoded.stats.standoffs, 1)
end)
