local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Phone = require("evi_phone")

local function playerAt(x, y, z)
    return { ped = "player_ped_handle", x = x, y = y, z = z, heading = 0.0 }
end

local function makeRuntime(w, extra_hooks)
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function() return playerAt(1000.0, -1000.0, 12.0) end,
        get_hour = function() return 14 end,
        mission_active = function() return false end,
        nearest_ped = function() return nil end,
        ped_alive = function(_h) return true end,
        ped_coords = function(_h) return { x = 1003.0, y = -1000.0, z = 12.0 } end,
        ped_health = function(_h) return 100 end,
        prompt_on = function(_h, _t) return nil end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id) end,
        show_hint = function(_t, _b) end,
        world_label = function(_h, _t) end,
    }
    if type(extra_hooks) == "table" then
        for k, v in pairs(extra_hooks) do
            hooks[k] = v
        end
    end
    return Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 9999.0,
    })
end

T.test("phone snapshots expose pulse, targets, dossiers, crews, wire, allies and settings", function()
    local w = World.new({ seed = 6060, day = 1 })
    local fid = "vice_beach_crew"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 60
    rec.need = "respect"
    rec.goal = "own a piece of the district"
    World.apply_deed(w, { kind = "assault", target_id = rec.id, day = 1 })
    local rt = makeRuntime(w)
    rt:tick(0.5)

    local pulse = Phone.pulse(rt)
    T.equal(pulse.day, 1)
    T.equal(pulse.district_id, "vice_beach")
    T.equal(pulse.stats.records, #w.record_order)
    T.equal(pulse.stats.hideouts_total, 8)
    T.equal(pulse.stats.hideouts_found, 0)
    T.truthy(#pulse.top >= 1)
    T.truthy(#pulse.latest >= 2) -- initial war entries
    T.equal(pulse.encounter_active, false)
    T.equal(pulse.settings.masked, false)
    T.equal(pulse.settings.speech_enabled, true)

    local list = Phone.targets(rt)
    T.equal(list.active_record_id, nil)
    T.equal(list.targets[1].id, rec.id)
    T.equal(list.targets[1].need, "respect")
    T.equal(list.targets[1].tier, "Vengeful")

    local detail, derr = Phone.target_detail(rt, rec.id)
    T.equal(derr, nil)
    T.truthy(detail ~= nil)
    T.equal(detail.goal, "own a piece of the district")
    T.equal(detail.temper, "Drifter")
    T.equal(detail.traits[1], rec.traits[1])
    T.equal(detail.backstory[1], rec.backstory[1])
    T.truthy(detail.routine_now.text ~= nil)
    T.truthy(detail.routines.morning.text ~= nil and detail.routines.night.text ~= nil)
    T.equal(#detail.questions, #Data.INTERROGATION_QUESTIONS)
    T.equal(detail.can_message, true)
    T.equal(detail.can_recruit, true)
    local missing, merr = Phone.target_detail(rt, "does_not_exist")
    T.equal(missing, nil)
    T.truthy(string.find(tostring(merr), "not found", 1, true) ~= nil)

    local crews = Phone.crews(rt)
    T.equal(#crews.crews, 8)
    T.equal(#crews.hideouts, 8)
    T.equal(crews.district_id, "vice_beach")
    local local_h = nil
    for _, h in ipairs(crews.hideouts) do
        if h.is_local then local_h = h end
    end
    T.truthy(local_h ~= nil)
    T.equal(local_h.id, crews.local_hideout_id)
    T.equal(local_h.can_hit, true)
    T.equal(local_h.hit_today, false)
    T.equal(local_h.intel, true)
    T.truthy(local_h.product > 0 and local_h.cash > 0 and local_h.guards > 0)
    for _, h in ipairs(crews.hideouts) do
        if not h.is_local then
            T.equal(h.intel, false)
            T.equal(h.product, 0)
            T.equal(h.cash, 0)
            T.equal(h.guards, 0)
        end
    end
    local crew = crews.crews[1]
    T.equal(crew.id, "vice_beach_crew")
    T.equal(#crew.roster, 4)
    T.equal(crew.roster[1].rank_name, "Leader")
    T.truthy(#crew.roster[1].members == 1)

    local wire = Phone.wire(rt)
    T.equal(wire.district_id, "vice_beach")
    T.equal(wire.paper_name, "Vice Beach Post")
    T.equal(#wire.districts, 8)
    T.truthy(#wire.articles >= 1)
    T.truthy(#wire.chronicle >= 1)
    T.equal(#wire.memorials, 0)
    local other_wire = Phone.wire(rt, "downtown")
    T.equal(other_wire.district_id, "downtown")
    T.equal(other_wire.paper_name, "Downtown Ledger")

    -- Kill a crew leader and advance a day: upcoming street memorial appears.
    local victim = World.faction_leader(w, "little_haiti_syndicate")
    World.kill_record(w, victim.id, "player", 1)
    local wire2 = Phone.wire(rt)
    T.truthy(#wire2.memorials >= 1)
    T.equal(wire2.memorials[1].record_name, victim.name)
    T.equal(wire2.memorials[1].done, false)

    -- Recruit and call a companion: allies reflects called state.
    local rec2 = w.records[w.factions[fid].roster[3][1]]
    rec2.temper = "Drifter"
    World.recruit_record(w, rec2.id, 2)
    rt.companions[rec2.id] = { record_id = rec2.id, handle = "companion_handle" }
    local allies = Phone.allies(rt)
    T.equal(allies.companions, 1)
    T.truthy(#allies.recruits >= 1)
    T.equal(allies.recruits[1].called, true)

    World.set_masked(w, true)
    local settings = Phone.settings(rt)
    T.equal(settings.masked, true)
    T.equal(settings.speech_enabled, true)
    T.equal(settings.name_tags_enabled, true)
    T.equal(settings.phone_enabled, false)

    local ok, pong = Phone.handle_call(rt, "grudge.ping", {})
    T.equal(ok, true)
    T.equal(pong.app, "grudge")
    local bad, berr = Phone.handle_call(rt, "grudge.nope", {})
    T.equal(bad, false)
    T.truthy(string.find(tostring(berr), "unknown function", 1, true) ~= nil)
end)

T.test("phone actions update messages, interrogation, hideouts, recruits, toggles and day", function()
    local companion_spawns = 0
    local w = World.new({ seed = 7171, day = 1 })
    local fid = "sunset_cartel"
    local rec = w.records[w.factions[fid].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 80
    local rt = makeRuntime(w, {
        spawn_companion = function(_r, _player, cb)
            companion_spawns += 1
            cb("companion_ped_17", nil)
            return true
        end,
    })
    rt:tick(0.5)

    local ok, res = Phone.handle_call(rt, "grudge.action", { { action = "message", record_id = rec.id, kind = "peace" } })
    T.equal(ok, true)
    T.equal(res.ok, true)
    T.truthy(rec.hate < 25)
    T.equal(rec.truce_until_day, 4)
    T.truthy(string.find(res.message, "peace", 1, true) ~= nil)

    rec.hate = 80
    local ok2, res2 = Phone.handle_call(rt, "grudge.action", { { action = "interrogate", record_id = rec.id, question_id = "stash" } })
    T.equal(ok2, true)
    T.equal(res2.ok, true)
    T.truthy(string.find(res2.text, tostring(w.factions[fid].product), 1, true) ~= nil)
    T.truthy(string.find(res2.text, tostring(w.factions[fid].cash), 1, true) ~= nil)
    local _, badq = Phone.handle_call(rt, "grudge.action", { { action = "interrogate", record_id = rec.id, question_id = "nonsense" } })
    T.equal(badq.ok, false)
    T.truthy(string.find(badq.message, "Unknown question", 1, true) ~= nil)

    -- A hideout id from another district cannot be hit remotely through the
    -- phone action; only the local district hideout is a valid target.
    local remote = World.hideout_for_district(w, "downtown")
    local remote_product = remote.product
    local _, remote_res = Phone.handle_call(rt, "grudge.action", { { action = "hit_operation", hideout_id = remote.id } })
    T.equal(remote_res.ok, false)
    T.truthy(string.find(remote_res.message, "current district", 1, true) ~= nil)
    T.equal(remote.product, remote_product)

    local hideout = World.hideout_for_district(w, "vice_beach")
    local product_before = hideout.product
    local ok3, res3 = Phone.handle_call(rt, "grudge.action", { { action = "hit_operation" } })
    T.equal(ok3, true)
    T.equal(res3.ok, true)
    T.truthy(hideout.product < product_before)
    T.truthy(string.find(res3.message, "product", 1, true) ~= nil)
    local _, res3b = Phone.handle_call(rt, "grudge.action", { { action = "hit_operation" } })
    T.equal(res3b.ok, false)
    T.truthy(string.find(res3b.message, "already_hit_today", 1, true) ~= nil)

    -- Recruit a different living member, then call and dismiss.
    local rec2 = w.records[w.factions[fid].roster[3][1]]
    rec2.temper = "Drifter"
    rec2.hate = 50
    local _, rr = Phone.handle_call(rt, "grudge.action", { { action = "recruit", record_id = rec2.id } })
    T.equal(rr.ok, true)
    T.equal(rec2.status, "recruited")
    local _, called = Phone.handle_call(rt, "grudge.action", { { action = "call_recruit", record_id = rec2.id } })
    T.equal(called.ok, true)
    T.equal(companion_spawns, 1)
    T.truthy(rt.companions[rec2.id] ~= nil)
    local allies = Phone.allies(rt)
    T.equal(allies.companions, 1)
    T.equal(allies.recruits[1].called, true)
    local _, calledAgain = Phone.handle_call(rt, "grudge.action", { { action = "call_recruit", record_id = rec2.id } })
    T.equal(calledAgain.ok, false)
    local _, dismissed = Phone.handle_call(rt, "grudge.action", { { action = "dismiss_companions" } })
    T.equal(dismissed.ok, true)
    T.equal(next(rt.companions), nil)

    local _, mask = Phone.handle_call(rt, "grudge.action", { { action = "toggle_mask" } })
    T.equal(mask.ok, true)
    T.equal(w.masked, true)
    local _, speech = Phone.handle_call(rt, "grudge.action", { { action = "toggle_speech" } })
    T.equal(speech.ok, true)
    T.equal(rt.speech_enabled, false)
    local _, tags = Phone.handle_call(rt, "grudge.action", { { action = "toggle_name_tags" } })
    T.equal(tags.ok, true)
    T.equal(rt.name_tags_enabled, false)
    local _, dbg = Phone.handle_call(rt, "grudge.action", { { action = "toggle_debug" } })
    T.equal(dbg.ok, true)
    T.equal(rt.debug_overlay, true)

    local day_before = w.day
    local _, adv = Phone.handle_call(rt, "grudge.action", { { action = "advance_day" } })
    T.equal(adv.ok, true)
    T.equal(rt.world.day, day_before + 1)

    -- Mask is on from earlier: a nearby ped must not be adopted when the
    -- witnessed deed will be rejected; burner messages still work.
    rec.hate = 40
    local _, masked_msg = Phone.handle_call(rt, "grudge.action", { { action = "message", record_id = rec.id, kind = "threaten" } })
    T.equal(masked_msg.ok, true)
    T.truthy(rec.hate > 40)
    rt.hooks.nearest_ped = function() return "ambient_masked_01" end
    rt.hooks.ped_eligible = function() return true end
    rt.hooks.ped_model = function() return "amp_m_y_test_01" end
    local records_before = #w.record_order
    local _, masked_sim = Phone.handle_call(rt, "grudge.action", { { action = "simulate_assault" } })
    T.equal(masked_sim.ok, false)
    T.truthy(string.find(masked_sim.message, "Masked", 1, true) ~= nil)
    T.equal(#w.record_order, records_before)
    local _, unmask = Phone.handle_call(rt, "grudge.action", { { action = "toggle_mask" } })
    T.equal(unmask.ok, true)
    T.equal(w.masked, false)
    local _, sim = Phone.handle_call(rt, "grudge.action", { { action = "simulate_assault" } })
    T.equal(sim.ok, true)
    T.truthy(string.find(sim.message, "Assault", 1, true) ~= nil or string.find(sim.message, "assault", 1, true) ~= nil)
    T.equal(#w.record_order, records_before + 1)
end)
