local T = require("vise_test")
local Data = require("evi_data")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Speech = require("evi_speech")
local Phone = require("evi_phone")

local NEMESIS_PED = "nemesis_ped_0001"

local function makeRt(opts)
    local o = opts or {}
    local w = o.world or World.new({ seed = o.seed or 6100, day = 1 })
    local state = {
        mission = false,
        alive = true,
        coords = { x = 1003.0, y = -1000.0, z = 12.0 },
        health = 100,
        antagonize = false,
        speech = {},
        hints = {},
        prompt = { active = nil, next_id = 1, press = false },
        toasts = {},
    }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_t) return true, nil end,
        get_player = function() return { ped = "player_ped_handle", x = 1000.0, y = -1000.0, z = 12.0, heading = 0.0 } end,
        get_hour = function() return 10 end,
        mission_active = function() return state.mission end,
        pressed_debug = function() return false end,
        pressed_antagonize = function()
            local v = state.antagonize
            state.antagonize = false
            return v
        end,
        nearest_ped = function() return nil end,
        nearby_peds = function() return {} end,
        ped_alive = function(h) return state.alive and h == NEMESIS_PED end,
        ped_dead = function(_h) return not state.alive end,
        ped_exists = function(_h) return state.alive end,
        ped_coords = function(_h) return state.coords end,
        ped_health = function(_h) return state.health end,
        spawn_nemesis = function(_r, _player, cb)
            cb(NEMESIS_PED, nil)
            return true
        end,
        show_hint = function(title, body)
            state.hints[#state.hints + 1] = { title = title, body = body }
        end,
        world_label = function(_h, _t) end,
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
        play_speech = function(ped, hash, _force)
            state.speech[#state.speech + 1] = { ped = ped, hash = hash }
            return true
        end,
    }
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = w,
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
        encounter_timeout = 300.0,
        initial_settle_seconds = 0.0,
        settle_seconds = 0.0,
        scan_interval = 99.0,
        settings = o.settings or { encounter_standoff_seconds = 6.0, fists_only_chance = 0.0, talk_down_enabled = true },
    })
    return rt, state, w, rec
end

local function startAmbush(rt)
    rt:tick(0.5) -- load/first poll (player)
    rt:queue_action("trigger_ambush")
    rt:tick(0.5) -- start encounter + spawn + arm standoff
    rt:tick(0.1) -- prompt refresh
end

T.test("standoff prompt talks down a wavering nemesis and resolves with a cooldown", function()
    local w = World.new({ seed = 6101, day = 1 })
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 25
    local rt, state = makeRt({ world = w, rec = rec, seed = 6101 })
    startAmbush(rt)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(rt.world.active_encounter.phase, "standoff")
    T.equal(rt.world.stats.standoffs, 1)
    T.truthy(rt.prompt ~= nil and rt.prompt.kind == "talk_down")
    T.equal(state.prompt.active.text, "TALK DOWN " .. string.upper(rec.name))
    local logs = table.concat(rt.logs, "\n")
    T.truthy(string.find(logs, "encounter standoff: " .. rec.name, 1, true) ~= nil)
    T.truthy(string.find(logs, "nerve 50 waver", 1, true) ~= nil)

    state.prompt.press = true
    rt:tick(0.1)
    state.prompt.press = false
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.encounter_handle, nil)
    T.equal(rec.status, "alive")
    T.equal(rec.hate, 20)
    T.equal(rt.world.stats.talked_downs, 1)
    T.equal(rt.world.cooldowns[rec.id], 4)
    logs = table.concat(rt.logs, "\n")
    T.truthy(string.find(logs, "standoff talk_down: " .. rec.name .. " -> talked_down", 1, true) ~= nil)
    T.truthy(string.find(logs, "encounter resolved: talked_down", 1, true) ~= nil)
    T.equal(state.speech[#state.speech].hash, Speech.CONTEXTS.bye)
    rt:tick(0.1)
    T.equal(rt.prompt, nil)
    T.equal(state.prompt.active, nil)
end)

T.test("refused talk-down turns into a fight; F9 provokes a coward into surrendering loot", function()
    local w = World.new({ seed = 6102, day = 1 })
    local hot = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    hot.temper = "Hothead"
    hot.hate = 60
    local rt, state = makeRt({ world = w, rec = hot, seed = 6102 })
    startAmbush(rt)
    T.equal(rt.prompt.kind, "talk_down")
    state.prompt.press = true
    rt:tick(0.1)
    state.prompt.press = false
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(rt.world.active_encounter.phase, "fight")
    T.truthy(rt.world.active_encounter.nerve >= 65)
    rt:tick(0.1)
    T.truthy(rt.prompt ~= nil and rt.prompt.kind == "interrogate")
    T.equal(state.prompt.active.text, "INTERROGATE " .. string.upper(hot.name))
    local logs = table.concat(rt.logs, "\n")
    T.truthy(string.find(logs, "isn't backing down", 1, true) ~= nil)
    local saw_standoff_signal = false
    for _, s in ipairs(rt.signals) do
        if s.kind == "standoff" then
            saw_standoff_signal = true
        end
    end
    T.truthy(saw_standoff_signal)

    -- F9 during a standoff with a Coward: surrender, loot, left alive.
    local w2 = World.new({ seed = 6103, day = 1 })
    local cow = w2.records[w2.factions["vice_beach_crew"].roster[4][1]]
    cow.temper = "Coward"
    cow.hate = 25
    local faction = w2.factions[cow.faction_id]
    local cash_before = faction.cash
    local rt2, state2 = makeRt({ world = w2, rec = cow, seed = 6103 })
    startAmbush(rt2)
    T.equal(rt2.prompt.kind, "talk_down")
    state2.antagonize = true
    rt2:tick(0.1)
    T.equal(rt2.world.active_encounter, nil)
    T.equal(rt2.encounter_handle, nil)
    T.equal(cow.status, "alive")
    T.equal(rt2.world.stats.surrenders, 1)
    T.truthy(rt2.world.stats.loot_cash > 0)
    T.equal(faction.cash, cash_before - rt2.world.stats.loot_cash)
    T.equal(state2.speech[#state2.speech].hash, Speech.CONTEXTS.thanks)
    local any_toast = false
    for _, t in ipairs(rt2.toasts) do
        if string.find(t.text, "surrendered", 1, true) ~= nil then
            any_toast = true
        end
    end
    T.truthy(any_toast)
    T.truthy(string.find(table.concat(rt2.logs, "\n"), "standoff provoke: " .. cow.name .. " -> surrendered", 1, true) ~= nil)
end)

T.test("standoff timer expiry backs down a coward or escalates to a fight; phone actions route through the flow", function()
    local w = World.new({ seed = 6104, day = 1 })
    local cow = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    cow.temper = "Coward"
    cow.hate = 25
    local rt = makeRt({ world = w, rec = cow, seed = 6104, settings = { encounter_standoff_seconds = 1.0, fists_only_chance = 0.0, talk_down_enabled = true } })
    startAmbush(rt)
    T.equal(rt.world.active_encounter.phase, "standoff")
    for _ = 1, 12 do
        if rt.world.active_encounter == nil then
            break
        end
        rt:tick(0.5)
    end
    T.equal(rt.world.active_encounter, nil)
    T.equal(rt.world.stats.talked_downs, 1)
    T.equal(cow.status, "alive")
    local logs = table.concat(rt.logs, "\n")
    T.truthy(string.find(logs, "standoff expired: " .. cow.name .. " -> backed_down", 1, true) ~= nil)

    -- Hothead expiry escalates to fight and the prompt returns to INTERROGATE.
    local w2 = World.new({ seed = 6105, day = 1 })
    local hot = w2.records[w2.factions["vice_beach_crew"].roster[4][1]]
    hot.temper = "Hothead"
    hot.hate = 40
    local rt2, state2 = makeRt({ world = w2, rec = hot, seed = 6105, settings = { encounter_standoff_seconds = 1.0, fists_only_chance = 0.0, talk_down_enabled = true } })
    startAmbush(rt2)
    for _ = 1, 12 do
        if rt2.world.active_encounter ~= nil and rt2.world.active_encounter.phase == "fight" then
            break
        end
        rt2:tick(0.5)
    end
    T.truthy(rt2.world.active_encounter ~= nil)
    T.equal(rt2.world.active_encounter.phase, "fight")
    rt2:tick(0.1)
    T.truthy(rt2.prompt ~= nil and rt2.prompt.kind == "interrogate")
    T.equal(state2.prompt.active.text, "INTERROGATE " .. string.upper(hot.name))
    T.truthy(string.find(table.concat(rt2.logs, "\n"), "-> fight", 1, true) ~= nil)

    -- Phone actions: talk_down on a hold type is refused; provoke on a coward surrenders.
    local w4 = World.new({ seed = 6108, day = 1 })
    local hot4 = w4.records[w4.factions["vice_beach_crew"].roster[4][1]]
    hot4.temper = "Hothead"
    hot4.hate = 60
    local rt4 = makeRt({ world = w4, rec = hot4, seed = 6108 })
    startAmbush(rt4)
    local ok, refused = Phone.handle_call(rt4, "grudge.action", { { action = "talk_down" } })
    T.equal(ok, true)
    T.equal(refused.ok, true)
    T.truthy(string.find(refused.message, "isn't backing down", 1, true) ~= nil)
    T.equal(rt4.world.active_encounter.phase, "fight")
    local w3 = World.new({ seed = 6106, day = 1 })
    local cow3 = w3.records[w3.factions["vice_beach_crew"].roster[4][1]]
    cow3.temper = "Coward"
    cow3.hate = 25
    local rt3 = makeRt({ world = w3, rec = cow3, seed = 6106 })
    startAmbush(rt3)
    local ok3, prov = Phone.handle_call(rt3, "grudge.action", { { action = "provoke" } })
    T.equal(ok3, true)
    T.equal(prov.ok, true)
    T.equal(rt3.world.active_encounter, nil)
    T.equal(rt3.world.stats.surrenders, 1)
    local ok4, none = Phone.handle_call(rt3, "grudge.action", { { action = "talk_down" } })
    T.equal(ok4, true)
    T.equal(none.ok, false)
    T.truthy(string.find(none.message, "No standoff", 1, true) ~= nil)
end)

T.test("standoff disabled keeps the classic prompt flow and fists-only rolls apply to the encounter", function()
    local w = World.new({ seed = 6107, day = 1 })
    local rec = w.records[w.factions["vice_beach_crew"].roster[4][1]]
    rec.temper = "Drifter"
    rec.hate = 50
    local rt, state2 = makeRt({ world = w, rec = rec, seed = 6107, settings = { encounter_standoff_seconds = 0.0, fists_only_chance = 1.0 } })
    startAmbush(rt)
    T.truthy(rt.world.active_encounter ~= nil)
    T.equal(rt.world.active_encounter.phase, "approach")
    T.equal(rt.world.active_encounter.fists_only, true)
    T.equal(rt.world.stats.standoffs, 0)
    T.truthy(rt.prompt ~= nil and rt.prompt.kind == "interrogate")
    T.equal(state2.prompt.active.text, "INTERROGATE " .. string.upper(rec.name))
end)
