local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")

local function makeEnv(opts)
    local o = opts or {}
    local state = {
        player = { ped = "player_ped_handle", x = 1000.0, y = -1000.0, z = 12.0, heading = 0.0 },
        mission = false,
        hour = 10,
        nearby = o.nearby or {},
        coords = o.coords or {},
        nearest = o.nearest,
        health = o.health or {},
        dead = {},
        antagonize = false,
        labels = {},
        hints = {},
        speech = {},
        prompt = { active = nil, next_id = 1, press = false },
    }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_text) return true, nil end,
        get_player = function()
            return { ped = state.player.ped, x = state.player.x, y = state.player.y, z = state.player.z, heading = 0.0 }
        end,
        get_hour = function() return state.hour end,
        mission_active = function() return state.mission end,
        pressed_debug = function() return false end,
        pressed_antagonize = function()
            local v = state.antagonize
            state.antagonize = false
            return v
        end,
        nearby_peds = function() return state.nearby end,
        nearest_ped = function() return state.nearest end,
        ped_model = function(_h) return "amp_m_y_street_01" end,
        ped_eligible = function(_h) return true end,
        ped_coords = function(h) return state.coords[h] end,
        ped_exists = function(h) return state.dead[h] ~= true end,
        ped_dead = function(h) return state.dead[h] == true end,
        ped_health = function(h) return state.health[h] or 100 end,
        ped_in_combat = function(_h, _p) return false end,
        damaged_by_player = function(_h, _p) return nil end,
        show_hint = function(title, body)
            state.hints[#state.hints + 1] = { title = title, body = body }
        end,
        world_label = function(handle, text)
            state.labels[#state.labels + 1] = { handle = handle, text = text }
        end,
        prompt_on = function(handle, text)
            local id = state.prompt.next_id
            state.prompt.next_id += 1
            state.prompt.active = { id = id, handle = handle, text = text }
            return id
        end,
        prompt_pressed = function(id)
            return state.prompt.press == true and state.prompt.active ~= nil and state.prompt.active.id == id
        end,
        prompt_remove = function(id)
            if state.prompt.active ~= nil and state.prompt.active.id == id then
                state.prompt.active = nil
            end
        end,
        play_speech = function(ped, _hash, _force)
            state.speech[#state.speech + 1] = ped
            return true
        end,
    }
    local w = o.world or World.new({ seed = o.seed or 5150, day = 1 })
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 9999.0,
        scan_interval = 1.0,
        initial_settle_seconds = 0.0,
        settle_seconds = 0.0,
        jump_settle_seconds = 0.0,
    })
    return rt, state, w
end

local function signalKinds(rt)
    local kinds = {}
    for _, s in ipairs(rt.signals) do
        kinds[s.kind] = (kinds[s.kind] or 0) + 1
    end
    return kinds
end

T.test("ambient scan names nearby strangers, draws nameplates and shows a first-meeting card", function()
    local rt, state, w = makeEnv({
        nearby = { "ped_far_00000003", "ped_b_0000000002", "ped_a_0000000001" },
        coords = {
            ped_a_0000000001 = { x = 1002.0, y = -1000.0, z = 12.0 },
            ped_b_0000000002 = { x = 1004.0, y = -1000.0, z = 12.0 },
            ped_far_00000003 = { x = 1045.0, y = -1000.0, z = 12.0 },
        },
    })
    rt:tick(0.5) -- first poll sets the player
    T.equal(next(rt.ambient_seen), nil)
    rt:tick(0.5) -- scan runs
    local name_a = rt.ambient_seen["ped_a_0000000001"] and rt.ambient_seen["ped_a_0000000001"].person.name
    local name_b = rt.ambient_seen["ped_b_0000000002"] and rt.ambient_seen["ped_b_0000000002"].person.name
    T.truthy(type(name_a) == "string" and #name_a > 3)
    T.truthy(type(name_b) == "string" and #name_b > 3)
    T.truthy(name_a ~= name_b)
    T.equal(rt.ambient_seen["ped_far_00000003"], nil)
    -- Transient names do not touch the save registry until you deal with the person.
    T.equal(World.people_count(w), 0)

    local labeled_a, labeled_b = false, false
    for _, l in ipairs(state.labels) do
        if l.handle == "ped_a_0000000001" and string.find(l.text, name_a, 1, true) ~= nil then
            labeled_a = true
        end
        if l.handle == "ped_b_0000000002" and string.find(l.text, name_b, 1, true) ~= nil then
            labeled_b = true
        end
        T.truthy(l.handle ~= "ped_far_00000003")
    end
    T.truthy(labeled_a and labeled_b)
    -- Nearest face gets a first-meeting card and a meet signal.
    T.truthy(rt.name_card ~= nil)
    T.equal(rt.name_card.card.title, name_a)
    T.truthy(string.find(table.concat(rt.name_card.card.lines, "\n"), "F9", 1, true) ~= nil)
    local kinds = signalKinds(rt)
    T.equal(kinds.meet, 1)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "named ped", 1, true) ~= nil)
end)

T.test("prompt greets the nearest named ped and F9 antagonizes them into a nemesis", function()
    local rt, state, w = makeEnv({
        nearby = { "ped_a_0000000001" },
        coords = { ped_a_0000000001 = { x = 1002.0, y = -1000.0, z = 12.0 } },
        health = { ped_a_0000000001 = 100 },
    })
    rt:tick(0.5)
    rt:tick(0.5)
    T.truthy(state.prompt.active ~= nil)
    local person_before = rt.ambient_seen["ped_a_0000000001"].person
    local name = person_before.name
    T.equal(state.prompt.active.handle, "ped_a_0000000001")
    T.equal(state.prompt.active.text, "GREET " .. string.upper(name))
    T.equal(rt.prompt.kind, "greet")

    -- Prompt press = greet.
    state.prompt.press = true
    rt:tick(0.1)
    state.prompt.press = false
    T.equal(World.people_count(w), 1)
    local person = w.people[rt.world.people_order[1]]
    T.equal(person.name, name)
    T.equal(person.greet, 1)
    T.equal(person.standing, Data.PERSON_STANDING_NEUTRAL + Data.GREET_STANDING)
    T.equal(person.met, 1)
    T.equal(#state.speech, 1)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "greet (prompt): " .. name, 1, true) ~= nil)
    T.truthy(signalKinds(rt).greet == 1)

    -- First F9 makes them wary (no nemesis yet).
    state.antagonize = true
    rt:tick(0.1)
    T.equal(person.standing, 30)
    T.equal(person.antagonize, 1)
    T.equal(person.linked_record_id, nil)
    T.equal(signalKinds(rt).response, nil)
    rt:tick(0.5) -- let the antagonize debounce and scan refresh pass

    -- Second F9 turns them hostile: street response + promotion into a nemesis.
    state.antagonize = true
    rt:tick(0.5)
    T.equal(person.standing, 12)
    T.equal(person.antagonize, 2)
    T.equal(World.person_disposition(person), "Hostile")
    T.truthy(person.linked_record_id ~= nil)
    local rec = w.records[person.linked_record_id]
    T.truthy(rec ~= nil)
    T.equal(rec.source, "ambient")
    T.equal(rec.name, name)
    T.equal(rec.hate, Data.TIER_RESENTFUL)
    T.truthy(signalKinds(rt).response ~= nil)
    T.truthy(signalKinds(rt).nemesis ~= nil)
    T.truthy(#state.speech >= 2)
    local all_labels = table.concat(rt.logs, "\n")
    T.truthy(string.find(all_labels, "antagonize (F9): " .. name, 1, true) ~= nil)
    T.truthy(string.find(all_labels, "is now a nemesis", 1, true) ~= nil)
    -- Greeting/speech stayed on the interacting ped.
    T.equal(state.speech[1], "ped_a_0000000001")
end)

T.test("assaulting a named ped promotes the same identity, alerts witnesses and safety holds pause scanning", function()
    local rt, state, w = makeEnv({
        nearby = { "ped_a_0000000001", "ped_w_0000000002" },
        coords = {
            ped_a_0000000001 = { x = 1002.0, y = -1000.0, z = 12.0 },
            ped_w_0000000002 = { x = 1008.0, y = -1000.0, z = 12.0 },
        },
        nearest = "ped_a_0000000001",
        health = { ped_a_0000000001 = 100, ped_w = 100 },
    })
    rt:tick(0.5)
    rt:tick(0.5)
    local seen_name = rt.ambient_seen["ped_a_0000000001"].person.name
    local witness_name = rt.ambient_seen["ped_w_0000000002"].person.name
    T.truthy(rt.tracked ~= nil and rt.tracked.handle == "ped_a_0000000001")

    state.health["ped_a_0000000001"] = 55
    rt:tick(0.5)
    T.truthy(rt.tracked.record_id ~= nil)
    local rec = w.records[rt.tracked.record_id]
    T.equal(rec.name, seen_name)
    T.equal(rec.source, "ambient")
    T.truthy(rec.hate > 0)
    -- The bystander is now a persistent witness who remembers what happened.
    T.equal(World.people_count(w), 2)
    local witness = nil
    for _, pid in ipairs(w.people_order) do
        if w.people[pid].name == witness_name then
            witness = w.people[pid]
        end
    end
    T.truthy(witness ~= nil)
    T.equal(witness.standing, Data.PERSON_STANDING_NEUTRAL - Data.WITNESS_STANDING)
    T.truthy(signalKinds(rt).witness ~= nil)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "game deed assault -> " .. seen_name, 1, true) ~= nil)

    -- Mission/cutscene hold clears the street and stops scanning, cards and labels.
    state.mission = true
    rt:tick(0.5)
    T.equal(next(rt.ambient_seen), nil)
    T.equal(rt.tracked, nil)
    T.equal(rt.prompt, nil)
    T.equal(state.prompt.active, nil)
    local labels_before = #state.labels
    local signals_before = #rt.signals
    rt:tick(0.9)
    T.equal(next(rt.ambient_seen), nil)
    T.equal(#state.labels, labels_before)
    T.equal(#rt.signals, signals_before)
    state.mission = false
    rt:tick(0.5)
    rt:tick(0.9)
    T.equal(next(rt.ambient_seen), nil) -- 2.5 s post-busy settle not elapsed yet
end)

T.test("hideout proximity reveals the hideout and gates local operation hits", function()
    local rt, state, w = makeEnv({ nearby = {} })
    local hideout = World.hideout_for_district(w, "vice_beach")
    T.equal(hideout.discovered, false)
    rt:tick(0.5)
    rt:tick(0.5)
    T.equal(hideout.discovered, true)
    T.truthy(signalKinds(rt).hideout ~= nil)
    local hinted = false
    for _, h in ipairs(state.hints) do
        if h.title == "HIDEOUT FOUND" then
            hinted = true
        end
    end
    T.truthy(hinted)

    -- Walk away from the district anchor: a local hit is refused.
    state.player.x = 1080.0
    rt:tick(0.5)
    rt:queue_action("hit_operation")
    rt:tick(0.1)
    T.equal(hideout.last_hit_day, 0)
    T.truthy(string.find(table.concat(rt.logs, "\n"), "too_far_from_hideout", 1, true) ~= nil or #rt.toasts > 0)

    -- Back at the anchor the hit lands.
    state.player.x = 1000.0
    rt:tick(0.5)
    rt:queue_action("hit_operation")
    rt:tick(0.1)
    T.equal(hideout.last_hit_day, rt.world.day)
end)
