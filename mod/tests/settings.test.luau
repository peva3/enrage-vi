local T = require("vise_test")
local Settings = require("evi_settings")
local World = require("evi_world")
local Runtime = require("evi_runtime")
local Phone = require("evi_phone")

T.test("settings sanitize defaults, types, bounds and unknown keys", function()
    local cfg, applied, errors = Settings.sanitize(nil)
    T.equal(applied, 0)
    T.equal(#errors, 0)
    T.equal(cfg.auto_ambush, true)
    T.equal(cfg.encounter_standoff_seconds, 6.0)
    T.equal(cfg.fists_only_chance, 0.25)
    T.equal(cfg.calm_while_wanted, true)
    T.equal(cfg.interior_hold, false)
    T.equal(cfg.companion_limit, 3)

    local custom, n, errs = Settings.sanitize({
        auto_ambush = false,
        encounter_standoff_seconds = 99,
        encounter_timeout = 5,
        fists_only_chance = 1.5,
        companion_limit = -4,
        greet_cooldown = "fast",
        scan_enabled = 1,
        interior_hold = true,
        unknown_key = 123,
    })
    T.equal(custom.auto_ambush, false)
    T.equal(custom.encounter_standoff_seconds, 20.0)
    T.equal(custom.encounter_timeout, 20.0)
    T.equal(custom.fists_only_chance, 1.0)
    T.equal(custom.companion_limit, 0.0)
    T.equal(custom.greet_cooldown, 4.0) -- invalid type keeps default
    T.equal(custom.scan_enabled, true) -- invalid type keeps default
    T.equal(custom.interior_hold, true)
    T.equal(custom.unknown_key, nil)
    T.equal(n, 6)
    T.truthy(#errs >= 6)
    local joined = table.concat(errs, "\n")
    T.truthy(string.find(joined, "greet_cooldown", 1, true) ~= nil)
    T.truthy(string.find(joined, "scan_enabled", 1, true) ~= nil)
    T.truthy(string.find(joined, "clamped", 1, true) ~= nil)

    local merged, mn = Settings.merge({ auto_ambush = false, scan_interval = 2.0 }, { auto_ambush = true, greet_enabled = false })
    T.equal(mn, 3)
    T.equal(merged.auto_ambush, true)
    T.equal(merged.scan_interval, 2.0)
    T.equal(merged.greet_enabled, false)

    local lines = Settings.describe(custom)
    T.equal(#lines, 2)
    T.truthy(string.find(lines[1], "Auto ambush: off", 1, true) ~= nil)
    T.truthy(string.find(lines[2], "Wanted calm: on", 1, true) ~= nil)
end)

local function makeRuntime(load_settings, opts, extra_hooks)
    local state = { labels = {} }
    local hooks = {
        load_saved_text = function() return nil end,
        save_text = function(_t) return true, nil end,
        load_settings = load_settings,
        save_settings = function(cfg)
            state.saved = cfg
            return true
        end,
        get_player = function() return { ped = "player_ped_handle", x = 1000.0, y = -1000.0, z = 12.0, heading = 0.0 } end,
        get_hour = function() return 10 end,
        mission_active = function() return false end,
        pressed_debug = function() return false end,
        pressed_antagonize = function() return false end,
        nearest_ped = function() return nil end,
        nearby_peds = function() return { "ped_a_0000000001" } end,
        ped_model = function(_h) return "m" end,
        ped_eligible = function(_h) return true end,
        ped_coords = function(_h) return { x = 1002.0, y = -1000.0, z = 12.0 } end,
        ped_exists = function(_h) return true end,
        ped_dead = function(_h) return false end,
        ped_health = function(_h) return 100 end,
        ped_in_combat = function(_h, _p) return false end,
        prompt_on = function(_h, text)
            state.prompt_text = text
            return 1
        end,
        prompt_pressed = function(_id) return false end,
        prompt_remove = function(_id) end,
        show_hint = function(_t, _b) end,
        world_label = function(handle, text)
            state.labels[#state.labels + 1] = { handle = handle, text = text }
        end,
    }
    for k, v in pairs(extra_hooks or {}) do
        hooks[k] = v
    end
    local rt = Runtime.new({
        hooks = hooks,
        enable_menu = false,
        preloaded_world = World.new({ seed = 6200, day = 1 }),
        poll_interval = 0.5,
        save_interval = 99.0,
        encounter_check_interval = 999.0,
        initial_settle_seconds = 0.0,
        settle_seconds = 0.0,
        settings = opts,
    })
    return rt, state
end

T.test("runtime loads sanitized settings from hooks, gates scan/labels and persists toggles", function()
    local rt, state = makeRuntime(function()
        return {
            scan_enabled = false,
            nameplates_enabled = false,
            greet_enabled = false,
            auto_ambush = false,
            encounter_standoff_seconds = 99,
            fists_only_chance = 2,
            companion_limit = -3,
            greet_cooldown = "fast",
        }
    end, nil)
    T.equal(rt.settings.encounter_standoff_seconds, 20.0)
    T.equal(rt.settings.fists_only_chance, 1.0)
    T.equal(rt.settings.companion_limit, 0.0)
    T.equal(rt.settings.greet_cooldown, 4.0)
    T.equal(rt.settings.scan_enabled, false)
    T.equal(rt.settings.auto_ambush, false)
    T.truthy(#rt.settings_errors >= 4)
    rt:tick(0.5)
    rt:tick(0.5)
    T.equal(next(rt.ambient_seen), nil) -- scanning disabled
    T.equal(#state.labels, 0)
    T.equal(rt.prompt, nil)

    rt:queue_action("toggle_auto_ambush")
    rt:tick(0.1)
    T.equal(rt.settings.auto_ambush, true)
    T.equal(state.saved.auto_ambush, true)
    rt:queue_action("toggle_fists_only")
    rt:tick(0.1)
    T.equal(rt.settings.fists_only_chance, 0.0)
    T.equal(state.saved.fists_only_chance, 0.0)
    rt:queue_action("toggle_calm_wanted")
    rt:tick(0.1)
    T.equal(rt.settings.calm_while_wanted, false)
    T.equal(state.saved.calm_while_wanted, false)

    local ok, res = Phone.handle_call(rt, "grudge.action", { { action = "toggle_auto_ambush" } })
    T.equal(ok, true)
    T.equal(res.ok, true)
    T.equal(rt.settings.auto_ambush, false)
    T.truthy(string.find(res.message, "Auto ambush off", 1, true) ~= nil)
    local ok2, res2 = Phone.handle_call(rt, "grudge.action", { { action = "toggle_fists_only" } })
    T.equal(ok2, true)
    T.equal(res2.ok, true)
    T.equal(rt.settings.fists_only_chance, 1.0)
    T.truthy(string.find(res2.message, "Fists-only encounters on", 1, true) ~= nil)
    local ok3, res3 = Phone.handle_call(rt, "grudge.action", { { action = "toggle_calm_wanted" } })
    T.equal(ok3, true)
    T.equal(res3.ok, true)
    T.equal(rt.settings.calm_while_wanted, true)
end)

T.test("settings hook failures are non-fatal and direct options override saved values with sane bounds", function()
    local rt, state = makeRuntime(function() error("storage exploded") end, { auto_ambush = false, scan_interval = 0.1, encounter_standoff_seconds = 3.0 })
    T.equal(rt.settings.auto_ambush, false)
    T.equal(rt.settings.scan_interval, 0.25) -- clamped lower bound
    T.equal(rt.settings.encounter_standoff_seconds, 3.0)
    T.equal(rt.settings.nameplates_enabled, true)
    rt:tick(0.5)
    rt:tick(0.5) -- scan interval 0.25 -> scan runs, nameplates enabled
    T.truthy(next(rt.ambient_seen) ~= nil)
    T.truthy(#state.labels >= 1)
    T.equal(state.saved, nil) -- nothing saved yet
end)
