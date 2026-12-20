local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local function freshWorld(seed)
    return World.new({ seed = seed or 515151, day = 1 })
end

T.test("gang hideouts exist per faction, can be revealed, hit once per day and seized in war", function()
    local w = freshWorld(7171)
    T.equal(#w.hideout_order, 8)
    for _, fid in ipairs(w.faction_order) do
        local hideout = World.hideout_for_faction(w, fid)
        T.truthy(hideout ~= nil, "hideout exists for " .. fid)
        T.equal(hideout.faction_id, fid)
        T.equal(hideout.district_id, w.factions[fid].home)
        T.truthy(hideout.product > 0 and hideout.cash > 0 and hideout.guards > 0)
        T.equal(hideout.discovered, false)
    end
    local fid = "vice_beach_crew"
    local hideout = World.hideout_for_faction(w, fid)
    local leader = World.faction_leader(w, fid)
    leader.temper = "Drifter"
    leader.hate = 0
    local fp_before = w.factions[fid].product
    local fc_before = w.factions[fid].cash
    local hp_before = hideout.product
    local hc_before = hideout.cash

    local revealed = World.reveal_hideout(w, hideout.id, 2)
    T.equal(revealed.discovered, true)
    local res, err = World.hit_operation(w, hideout.id, 2)
    T.truthy(res ~= nil)
    T.equal(err, nil)
    T.equal(res.type, "operation_hit")
    T.equal(hideout.discovered, true)
    T.equal(hideout.last_hit_day, 2)
    T.truthy(hideout.product < hp_before)
    T.truthy(hideout.cash < hc_before)
    T.truthy(res.loot_product > 0 and res.loot_cash > 0)
    T.truthy(w.factions[fid].product < fp_before)
    T.truthy(w.factions[fid].cash < fc_before)
    -- Hitting the leader's hideout is a robbery against him.
    T.truthy(leader.hate > 0)
    T.truthy(res.record_id == leader.id)
    -- Once per day.
    local again, aerr = World.hit_operation(w, hideout.id, 2)
    T.equal(again, nil)
    T.equal(aerr, "already_hit_today")
    local later = World.hit_operation(w, hideout.id, 3)
    T.truthy(later ~= nil)

    -- Seizure by another crew.
    local old_faction = hideout.faction_id
    local new_faction = "sunset_cartel"
    local cap = World.capture_hideout(w, hideout.id, new_faction, 4)
    T.truthy(cap ~= nil)
    T.equal(cap.type, "hideout_seized")
    T.equal(hideout.faction_id, new_faction)
    T.equal(cap.from_faction_id, old_faction)
    T.equal(cap.to_faction_id, new_faction)
    T.equal(hideout.discovered, false)
    T.truthy(World.hideout_for_faction(w, new_faction) ~= nil)
    local has_news = false
    for _, q in ipairs(w.news_queue) do
        if string.find(q.headline, "seizes", 1, true) ~= nil then
            has_news = true
        end
    end
    T.truthy(has_news)
    local none = World.capture_hideout(w, hideout.id, new_faction, 5)
    T.equal(none, nil)
end)

T.test("mask hides deeds unless unmasked is passed; wounds and routines are recorded", function()
    local w = freshWorld(8282)
    local rec = w.records[w.record_order[1]]
    rec.temper = "Drifter"
    rec.hate = 0
    World.set_masked(w, true)
    T.equal(w.masked, true)
    local masked_ev = World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1 })
    T.equal(masked_ev, nil)
    T.equal(rec.hate, 0)
    T.equal(#rec.wounds, 0)
    local unmasked_ev = World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1, unmasked = true })
    T.truthy(unmasked_ev ~= nil)
    T.equal(rec.hate, 10)
    T.equal(#rec.wounds, 1)
    local wound = rec.wounds[1]
    T.truthy(wound.part ~= nil and wound.kind ~= nil)
    T.equal(wound.severity, "graze")
    T.equal(wound.day, 1)
    T.equal(wound.cause, "assault")
    T.truthy(string.find(World.wound_summary(rec), wound.part, 1, true) ~= nil)

    -- Higher hate makes deeper wounds.
    rec.hate = 76
    local w2 = World.add_wound(w, rec.id, "player", 2)
    T.truthy(w2 ~= nil)
    T.equal(w2.severity, "critical")
    -- Wounds are capped.
    for _ = 1, 20 do
        World.add_wound(w, rec.id, "player", 3)
    end
    T.equal(#rec.wounds, Data.MAX_WOUNDS)

    World.set_masked(w, false)
    local normal_ev = World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 3 })
    T.truthy(normal_ev ~= nil)

    -- Routines are deterministic per record/hour and change by period.
    local r_morning = World.routine_for(rec, 8)
    local r_morning2 = World.routine_for(rec, 9)
    local r_afternoon = World.routine_for(rec, 14)
    local r_night = World.routine_for(rec, 22)
    T.equal(r_morning.period, "morning")
    T.equal(r_morning2.period, "morning")
    T.equal(r_morning.text, r_morning2.text)
    T.equal(r_afternoon.period, "afternoon")
    T.equal(r_night.period, "night")
    T.truthy(string.find(r_morning.text, Data.district(rec.district_id).name, 1, true) ~= nil)
    local lines = Presenter.record_lines(rec, w, 22)
    local joined = table.concat(lines, "\n")
    T.truthy(string.find(joined, "X-ray:", 1, true) ~= nil)
    T.truthy(string.find(joined, "Routine (night):", 1, true) ~= nil)
end)

T.test("sparing an active nemesis through recruit clears the encounter and records it", function()
    local w = freshWorld(9191)
    local rec = w.records[w.record_order[1]]
    rec.temper = "Drifter"
    rec.hate = 55
    T.truthy(World.begin_encounter(w, rec.id, 3) ~= nil)
    local started = w.stats.encounters_started
    local resolved = w.stats.encounters_resolved
    local res, err = World.recruit_record(w, rec.id, 3)
    T.truthy(res ~= nil)
    T.equal(err, nil)
    T.equal(w.active_encounter, nil)
    T.equal(rec.status, "recruited")
    T.equal(w.stats.encounters_resolved, resolved + 1)
    T.equal(w.stats.encounters_started, started)
    T.truthy(w.cooldowns[rec.id] ~= nil)
    -- Debug actions / presenter lines include new state.
    w.masked = true
    local dbg = Presenter.debug_lines(w, { district_id = rec.district_id, mission_active = false, companions = 1, prompt_text = "SPARE & RECRUIT TEST" })
    local joined = table.concat(dbg, "\n")
    T.truthy(string.find(joined, "Mask: ON", 1, true) ~= nil)
    T.truthy(string.find(joined, "Companions: 1", 1, true) ~= nil)
    T.truthy(string.find(joined, "Prompt: SPARE & RECRUIT TEST", 1, true) ~= nil)
end)
