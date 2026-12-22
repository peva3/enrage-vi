--!strict
-- enRAGE VI runtime adapter: connects the pure world core to VISE, VODKA and
-- GTA VI 1.0.2.1. Every native call is guarded and isolated behind hooks so
-- the runtime logic can be tested offline with fakes.

local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")
local Persist = require("evi_persist")
local Speech = require("evi_speech")
local Phone = require("evi_phone")
local Settings = require("evi_settings")
local Json = require("evi_json")

local ok_director, NpcDirector = pcall(require, "npc_director")
if not ok_director then
    NpcDirector = nil
end
local ok_prompt, PromptLib = pcall(require, "prompt_helpers")
if not ok_prompt then
    PromptLib = nil
end
local ok_gameui, GameUILib = pcall(require, "game_ui")
if not ok_gameui then
    GameUILib = nil
end
local ok_debugdraw, DebugDrawLib = pcall(require, "debug_draw")
if not ok_debugdraw then
    DebugDrawLib = nil
end

local Runtime = {}
Runtime.__index = Runtime

local function dist2d(ax: number, ay: number, bx: number, by: number): number
    local dx = ax - bx
    local dy = ay - by
    return math.sqrt(dx * dx + dy * dy)
end

local function native_call(name: string, signature: string, ...: any): (boolean, any, any)
    local v = (vise :: any)
    if type(v) ~= "table" or type(v.native) ~= "table" or type(v.native.call) ~= "function" then
        return false, nil, "vise.native unavailable"
    end
    local ok, a, b = pcall(v.native.call, name, signature, ...)
    if not ok then
        return false, nil, a
    end
    return true, a, b
end

local function make_default_hooks(self: any): any
    return {
        log = function(message: string)
            local v = (vise :: any)
            if type(v) == "table" and type(v.log) == "function" then
                pcall(v.log, message)
            end
        end,
        pressed_debug = function(): boolean
            local v = (vise :: any)
            if type(v) == "table" and type(v.input) == "table" and type(v.input.just_pressed) == "function" then
                local ok, down = pcall(v.input.just_pressed, "F8")
                return ok and down == true
            end
            return false
        end,
        pressed_antagonize = function(): boolean
            local v = (vise :: any)
            if type(v) == "table" and type(v.input) == "table" and type(v.input.just_pressed) == "function" then
                local ok, down = pcall(v.input.just_pressed, "F9")
                return ok and down == true
            end
            return false
        end,
        get_player = function(): any?
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return nil
            end
            local ok, ped = native_call("PLAYER::PLAYER_PED_ID", "->h")
            if not ok or type(ped) ~= "string" or not vise.native.handle_valid(ped) then
                return nil
            end
            local ok_pos, x, y, z = native_call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
            if not ok_pos then
                return nil
            end
            local ok_h, heading = native_call("ENTITY::GET_ENTITY_HEADING", "h->f32", ped)
            if not ok_h or type(heading) ~= "number" then
                heading = 0.0
            end
            return { ped = ped, x = x, y = y, z = z, heading = heading }
        end,
        get_hour = function(): number?
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return nil
            end
            local ok, hour = native_call("CLOCK::GET_CLOCK_HOURS", "->i32")
            if ok and type(hour) == "number" then
                return hour
            end
            return nil
        end,
        mission_active = function(): boolean
            local v = (vise :: any)
            if type(v) == "table" and type(v.story) == "table" and type(v.story.is_mission_active) == "function" then
                local ok, active = pcall(v.story.is_mission_active)
                return ok and active == true
            end
            return false
        end,
        -- Composite safety gate: true while the base game is in a state where
        -- spawned actors, prompts, hints or ambient adoption could interfere
        -- (story mission, cutscene, screen fade, player dead or not playing).
        -- Offline hosts have no valid player handle and therefore fail open;
        -- live game handles are validated first.
        game_busy = function(): (boolean, string?)
            local v = (vise :: any)
            if type(v) == "table" and type(v.story) == "table" and type(v.story.is_mission_active) == "function" then
                local ok, active = pcall(v.story.is_mission_active)
                if ok and active == true then
                    return true, "mission"
                end
            end
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return false, nil
            end
            local ok_ped, player_ped = native_call("PLAYER::PLAYER_PED_ID", "->h")
            if not ok_ped or type(player_ped) ~= "string" or #player_ped ~= 16 or not vise.native.handle_valid(player_ped) then
                return false, nil
            end
            local ok_dead, player_dead = native_call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", player_ped, false)
            if ok_dead and player_dead == true then
                return true, "dead"
            end
            local ok_cut, cutscene = native_call("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b")
            if ok_cut and cutscene == true then
                return true, "cutscene"
            end
            local ok_fo, faded = native_call("CAMERA::IS_SCREEN_FADED_OUT", "->b")
            if ok_fo and faded == true then
                return true, "fade"
            end
            local ok_fout, fading_out = native_call("CAMERA::IS_SCREEN_FADING_OUT", "->b")
            if ok_fout and fading_out == true then
                return true, "fade"
            end
            local ok_fin, fading_in = native_call("CAMERA::IS_SCREEN_FADING_IN", "->b")
            if ok_fin and fading_in == true then
                return true, "fade"
            end
            -- Do not use PLAYER::IS_PLAYER_CONTROL_ON here: on build 1.0.2.1
            -- that native is the interaction-validity query (it takes a prompt
            -- id, as VISE's prompt_helpers documents), so passing the player
            -- index returns false during normal gameplay and would hold the mod
            -- paused forever. IS_PLAYER_PLAYING(player) reports the live state.
            local ok_idx, pid = native_call("PLAYER::GET_PLAYER_INDEX", "->i32")
            if ok_idx and type(pid) == "number" then
                local ok_play, playing = native_call("PLAYER::IS_PLAYER_PLAYING", "i32->b", pid)
                if ok_play and playing ~= true then
                    return true, "not_playing"
                end
            end
            return false, nil
        end,
        nearest_ped = function(x: number, y: number, z: number, radius: number): string?
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return nil
            end
            if type(buffer) ~= "table" or type(buffer.create) ~= "function" then
                return nil
            end
            local out = buffer.create(16)
            local ok, found = native_call(
                "PED::GET_CLOSEST_PED",
                "v3,f32,b,b,buf,b,b,b,b->b",
                x, y, z, radius,
                true, true, out,
                false, false, false, false
            )
            if not ok or found ~= true then
                return nil
            end
            local candidate = buffer.readstring(out, 0, 16)
            if type(candidate) ~= "string" or #candidate ~= 16 then
                return nil
            end
            if type(vise.native.handle_valid) == "function" and not vise.native.handle_valid(candidate) then
                return nil
            end
            if self.player ~= nil and candidate == self.player.ped then
                return nil
            end
            return candidate
        end,
        -- Read-only nearby ped list for ambient identity and nameplates.
        -- PED::GET_PED_NEARBY_PEDS ("h,buf,i32->") writes a RAGE 9 managed
        -- scrArray* into out[0]; layout verified in VISE docs and VISE Menu's
        -- scarlett_runtime.cpp: count u64 at +0x10, 16-byte handles from +0x28.
        -- The array is reclaimed at the next wait, so it is copied in the same
        -- tick with vise.memory.read. Any failure yields an empty list and the
        -- runtime falls back to the single nearest ped.
        nearby_peds = function(_x: number, _y: number, _z: number, _radius: number): { string }
            local out: { string } = {}
            local v = (vise :: any)
            if type(v) ~= "table" or type(v.native) ~= "table" or type(v.native.call) ~= "function" or type(v.native.available) ~= "function" or not v.native.available() then
                return out
            end
            if type(buffer) ~= "table" or type(v.memory) ~= "table" or type(v.memory.read) ~= "function" then
                return out
            end
            local ok_ped, player_ped = native_call("PLAYER::PLAYER_PED_ID", "->h")
            if not ok_ped or type(player_ped) ~= "string" or #player_ped ~= 16 or not v.native.handle_valid(player_ped) then
                return out
            end
            local raw = buffer.create(32)
            local ok_list = native_call("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", player_ped, raw, -1)
            if not ok_list then
                return out
            end
            pcall(function()
                local lo = buffer.readu32(raw, 0)
                local hi = buffer.readu32(raw, 4)
                if lo == 0 and hi == 0 then
                    return
                end
                local addr = hi * 4294967296 + lo
                local header = v.memory.read(addr, 0x30)
                if type(header) ~= "buffer" then
                    return
                end
                local count = buffer.readu32(header, 0x10)
                local count_hi = buffer.readu32(header, 0x14)
                if count_hi ~= 0 or count == 0 or count > 64 then
                    return
                end
                local elems = v.memory.read(addr + 0x28, count * 16)
                if type(elems) ~= "buffer" then
                    return
                end
                for i = 0, count - 1 do
                    local h = buffer.readstring(elems, i * 16, 16)
                    if type(h) == "string" and #h == 16 and h ~= player_ped then
                        if type(v.native.handle_valid) ~= "function" or v.native.handle_valid(h) then
                            local ok_e, exists = native_call("ENTITY::DOES_ENTITY_EXIST", "h->b", h)
                            if not ok_e or exists == true then
                                out[#out + 1] = h
                            end
                        end
                    end
                end
            end)
            return out
        end,
        -- Ambient adoption guard: never adopt players, non-humans, mission or
        -- scripted/random-event peds, or peds already riding in vehicles.
        -- Fails open when the host has no valid local player handle (tests).
        ped_eligible = function(handle: string): boolean
            if type(handle) ~= "string" or #handle == 0 then
                return false
            end
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return true
            end
            local ok_ped, player_ped = native_call("PLAYER::PLAYER_PED_ID", "->h")
            if not ok_ped or type(player_ped) ~= "string" or #player_ped ~= 16 or not vise.native.handle_valid(player_ped) then
                return true
            end
            local ok_player, is_player = native_call("PED::IS_PED_A_PLAYER", "h->b", handle)
            if ok_player and is_player == true then
                return false
            end
            local ok_human, human = native_call("PED::IS_PED_HUMAN", "h->b", handle)
            if ok_human and human ~= true then
                return false
            end
            local ok_mission, mission = native_call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", handle)
            if ok_mission and mission == true then
                return false
            end
            local ok_vehicle, in_vehicle = native_call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", handle, false, false, false)
            if ok_vehicle and in_vehicle == true then
                return false
            end
            return true
        end,
        ped_in_combat = function(handle: string, player_ped: string): boolean?
            if type(handle) ~= "string" or type(player_ped) ~= "string" or #player_ped ~= 16 then
                return nil
            end
            local ok, fighting = native_call("PED::IS_PED_IN_COMBAT", "h,h->b", handle, player_ped)
            if ok then
                return fighting == true
            end
            return nil
        end,
        -- Read-only mission-entity query used to hold new content while a
        -- scripted / random-event actor is nearby (random events, stranger
        -- scenes and mission scenes that outlive the mission flag).
        ped_mission_entity = function(handle: string): boolean?
            if type(handle) ~= "string" or #handle ~= 16 then
                return nil
            end
            local ok, mission = native_call("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", handle)
            if ok then
                return mission == true
            end
            return nil
        end,
        player_in_vehicle = function(player_ped: string): boolean?
            if type(player_ped) ~= "string" or #player_ped ~= 16 then
                return nil
            end
            local ok, in_vehicle = native_call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", player_ped, false, false, false)
            if ok then
                return in_vehicle == true
            end
            return nil
        end,
        ped_model = function(handle: string): string?
            local ok, model = native_call("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)
            if ok and type(model) == "string" and #model > 0 then
                return model
            end
            return nil
        end,
        ped_health = function(handle: string): number?
            local ok, health = native_call("ENTITY::GET_ENTITY_HEALTH", "h->i32", handle)
            if ok and type(health) == "number" then
                return health
            end
            return nil
        end,
        ped_exists = function(handle: string): boolean
            local ok, exists = native_call("ENTITY::DOES_ENTITY_EXIST", "h->b", handle)
            return ok and exists == true
        end,
        ped_dead = function(handle: string): boolean
            local ok, dead = native_call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", handle, false)
            if not ok then
                local ok2, dead2 = native_call("ENTITY::IS_ENTITY_DEAD", "h->b", handle)
                return ok2 and dead2 == true
            end
            return dead == true
        end,
        ped_coords = function(handle: string): any?
            local ok, x, y, z = native_call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", handle, true)
            if ok then
                return { x = x, y = y, z = z }
            end
            return nil
        end,
        -- Corroborated 1.0.2.1 ABI: (entity, culprit, true, false) -> b.
        -- Returns nil when there is no live local player handle (offline test
        -- hosts), so the runtime can fall back to its injected health-drop tests.
        damaged_by_player = function(handle: string, player_ped: string): boolean?
            if type(handle) ~= "string" or type(player_ped) ~= "string" or #player_ped ~= 16 then
                return nil
            end
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return nil
            end
            local ok_ped, local_ped = native_call("PLAYER::PLAYER_PED_ID", "->h")
            if not ok_ped or type(local_ped) ~= "string" or #local_ped ~= 16 or not vise.native.handle_valid(local_ped) then
                return nil
            end
            local ok, damaged = native_call("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", handle, player_ped, true, false)
            if ok then
                return damaged == true
            end
            return nil
        end,
        show_hint = function(title: string, body: string)
            if GameUILib ~= nil and type(GameUILib.hint) == "function" then
                pcall(GameUILib.hint, title, body, 6)
            end
        end,
        prompt_on = function(handle: string, text: string): number?
            if PromptLib ~= nil and type(PromptLib.on) == "function" then
                local ok, id = pcall(PromptLib.on, handle, text, 0, 0, 1.0)
                if ok and type(id) == "number" then
                    return id
                end
            end
            return nil
        end,
        prompt_pressed = function(id: number): boolean
            if PromptLib ~= nil and type(PromptLib.pressed) == "function" then
                local ok, pressed = pcall(PromptLib.pressed, id)
                return ok and pressed == true
            end
            return false
        end,
        prompt_remove = function(id: number)
            if PromptLib ~= nil and type(PromptLib.remove) == "function" then
                pcall(PromptLib.remove, id)
            end
        end,
        prompt_set_text = function(id: number, text: string): boolean
            if PromptLib ~= nil and type(PromptLib.set_text) == "function" then
                local ok, done = pcall(PromptLib.set_text, id, text)
                return ok and done == true
            end
            return false
        end,
        world_label = function(handle: string, text: string)
            if type(handle) ~= "string" or #handle ~= 16 then
                return
            end
            if DebugDrawLib ~= nil and type(DebugDrawLib.text) == "function" then
                pcall(DebugDrawLib.text, handle, text, { lift = 1.4 })
            end
        end,
        on_companion_spawned = function(ped: string, player_ped: string?)
            if player_ped == nil then
                return
            end
            local ok_g, group = native_call("PED::GET_PED_GROUP_INDEX", "h->h", player_ped)
            if ok_g and type(group) == "string" and #group == 16 then
                native_call("PED::SET_PED_AS_GROUP_MEMBER", "h,h->", ped, group)
            end
            native_call("PED::SET_PED_CONFIG_FLAG", "h,i32,b->", ped, 222, true)
            local ok_h, player_group = native_call("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", player_ped)
            if ok_h and type(player_group) == "number" then
                native_call("PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", ped, player_group)
            end
        end,
        play_speech = function(ped: string, context_hash: number, force_id: number): boolean
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return false
            end
            if type(ped) ~= "string" or #ped ~= 16 then
                return false
            end
            local req = Speech.build_request(context_hash, force_id, Speech.VARIATION_ANY)
            local ok, result = native_call("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE", "h,buf->b", ped, req)
            return ok and (result == true or result == 1)
        end,
        -- VISE increments the story-save blob generation whenever the player
        -- loads a story save. Polling it lets the runtime switch to that
        -- save's own world instead of writing the old world with a stale
        -- generation (which VISE correctly refuses).
        save_generation = function(): number?
            local v = (vise :: any)
            if type(v) ~= "table" or type(v.gameui) ~= "table" or type(v.gameui.save_get) ~= "function" then
                return nil
            end
            local ok, gen = pcall(v.gameui.save_get, Persist.BASE_NAME)
            if ok and type(gen) == "number" then
                return gen
            end
            return nil
        end,
        -- Settings overrides live in VISE storage (JSON). Failures are
        -- non-fatal: defaults stay active.
        load_settings = function(): any?
            local v = (vise :: any)
            if type(v) ~= "table" or type(v.storage) ~= "table" or type(v.storage.get) ~= "function" then
                return nil
            end
            local ok, text = pcall(v.storage.get, Settings.STORAGE_KEY)
            if not ok or type(text) ~= "string" or text == "" then
                return nil
            end
            local decoded = Json.decode(text)
            if type(decoded) == "table" then
                return decoded
            end
            return nil
        end,
        save_settings = function(cfg: any): boolean
            local v = (vise :: any)
            if type(v) ~= "table" or type(v.storage) ~= "table" or type(v.storage.set) ~= "function" then
                return false
            end
            local ok_text, text = pcall(Json.encode, cfg)
            if not ok_text or type(text) ~= "string" then
                return false
            end
            local ok = pcall(v.storage.set, Settings.STORAGE_KEY, text)
            return ok == true
        end,
        -- Verified 1.0.2.1 ABI: PLAYER::GET_PLAYER_WANTED_LEVEL takes the
        -- 16-byte player ped handle ("h->i32"). Returns nil offline/no player.
        wanted_level = function(): number?
            if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
                return nil
            end
            local ok_ped, player_ped = native_call("PLAYER::PLAYER_PED_ID", "->h")
            if not ok_ped or type(player_ped) ~= "string" or #player_ped ~= 16 or not vise.native.handle_valid(player_ped) then
                return nil
            end
            local ok, level = native_call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", player_ped)
            if ok and type(level) == "number" then
                return math.floor(level)
            end
            return nil
        end,
        -- Interior detection hook: no ABI-verified indoor native is allowlisted
        -- yet, so the default is unknown (nil) and the interior hold stays off
        -- until a verified hook is supplied.
        in_interior = function(): boolean?
            return nil
        end,
    }
end

-- ---------------------------------------------------------------------------
-- Construction and menu
-- ---------------------------------------------------------------------------

-- Calm windows inspired by RDR2 enRAGE's [Calm] settings: no new encounters,
-- adoption or spawns right after loading, after the game takes/releases
-- control (busy gate), after a large position jump (fast travel/teleport) and
-- while a scripted/random-event actor (mission entity) stays near the player.
local DEFAULT_SETTLE_SECONDS = 2.5
local DEFAULT_JUMP_SETTLE_SECONDS = 4.0
local DEFAULT_STORY_SCENE_SECONDS = 900.0
local STORY_SCENE_SCAN_RADIUS = 60.0
local STORY_SCENE_CLEAR_DISTANCE = 200.0
local STORY_SCENE_RECENT_COOLDOWN = 60.0

function Runtime.new(opts: any?): any
    local o = opts or {}
    local initial_settle = if type(o.initial_settle_seconds) == "number" and o.initial_settle_seconds > 0 then o.initial_settle_seconds else 0.0
    local settle_seconds = if type(o.settle_seconds) == "number" and o.settle_seconds >= 0 then o.settle_seconds else DEFAULT_SETTLE_SECONDS
    local jump_settle_seconds = if type(o.jump_settle_seconds) == "number" and o.jump_settle_seconds >= 0 then o.jump_settle_seconds else DEFAULT_JUMP_SETTLE_SECONDS
    local story_scene_seconds = if type(o.story_scene_seconds) == "number" and o.story_scene_seconds > 0 then o.story_scene_seconds else DEFAULT_STORY_SCENE_SECONDS
    local self: any = setmetatable({
        opts = o,
        time = 0.0,
        settle_seconds = settle_seconds,
        jump_settle_seconds = jump_settle_seconds,
        story_scene_seconds = story_scene_seconds,
        settle_until = initial_settle,
        settle_reason = if initial_settle > 0 then "loading" else nil,
        story_scene = nil,
        story_scene_recent = nil,
        story_scene_recent_until = 0.0,
        last_pos = nil,
        last_pos_time = 0.0,
        save_readonly = false,
        load_problem = nil,
        save_blob_error = nil,
        last_save_error = nil,
        poll_accum = 0.0,
        poll_interval = o.poll_interval or 0.5,
        save_interval = o.save_interval or 2.0,
        save_accum = 0.0,
        save_disabled = false,
        loaded = false,
        dirty = false,
        world = nil,
        debug_overlay = false,
        toasts = {},
        name_card = nil,
        pending_actions = {},
        phone_inbox = {},
        phone_attached = false,
        phone_last_reply = nil,
        player = nil,
        district_id = Data.DISTRICTS[1].id,
        mission_active = false,
        game_busy = false,
        busy_reason = nil,
        display_hold = nil,
        safety_blocks = 0,
        settings = {},
        settings_applied = 0,
        settings_errors = {},
        wanted_level = 0,
        wanted_hold = false,
        in_interior = false,
        interior_hold_active = false,
        encounter_standoff_until = 0.0,
        encounter_standoff_armed = false,
        tracked = nil,
        -- Ambient identity: handle -> { person, dist, pos, card, last_seen }
        ambient_seen = {},
        scan_accum = 0.0,
        scan_interval = if type(o.scan_interval) == "number" and o.scan_interval > 0 then o.scan_interval else 1.0,
        person_seq = 0,
        last_meet_card_time = -100.0,
        pending_antagonize = false,
        last_antagonize_time = -100.0,
        -- Proactive signals (session feed for toasts, hints and GRUDGE PULSE).
        signals = {},
        signal_seq = 0,
        last_presence_key = "",
        hideout_announce_day = 0,
        encounter_handle = nil,
        encounter_ally_handles = {},
        encounter_allies_started = false,
        encounter_started = 0.0,
        encounter_escape = 0.0,
        encounter_spawn_failed = false,
        encounter_token = 0,
        spawn_pending = false,
        cast = nil,
        last_encounter_attempt = -100.0,
        last_hour = nil,
        current_hour = 12,
        prompt = nil,
        panel = nil,
        interrogate_index = 0,
        companions = {},
        companion_pending = {},
        companion_token = 0,
        companion_cast = nil,
        name_tags_enabled = true,
        speech_enabled = o.speech_enabled ~= false,
        speech_counter = 0,
        last_speech = nil,
        save_gen = nil,
        save_backend = nil,
        bridge = nil,
        logs = {},
    }, Runtime)
    local defaults = make_default_hooks(self)
    local hooks: any = {}
    for k, v in pairs(defaults) do
        hooks[k] = v
    end
    if type(o.hooks) == "table" then
        for k, v in pairs(o.hooks) do
            hooks[k] = v
        end
    end
    self.hooks = hooks
    if type(o.log) == "function" then
        self.log_fn = o.log
    elseif type(hooks.log) == "function" then
        self.log_fn = hooks.log
    else
        self.log_fn = function(_m: string) end
    end
    if self.settle_until > self.time then
        self:log(string.format("safety gate: settling (%.1fs) after loading", self.settle_until - self.time))
    end
    if o.preloaded_world ~= nil then
        self.world = o.preloaded_world
        self.loaded = true
    end
    self:_load_settings()
    return self
end

-- ---------------------------------------------------------------------------
-- Settings & tuning
-- ---------------------------------------------------------------------------

function Runtime:_load_settings()
    local saved: any? = nil
    if type(self.hooks.load_settings) == "function" then
        local ok, value = pcall(self.hooks.load_settings)
        if ok and type(value) == "table" then
            saved = value
        end
    end
    local merged: any = {}
    for k, v in pairs(saved or {}) do
        merged[k] = v
    end
    if type(self.opts.settings) == "table" then
        for k, v in pairs(self.opts.settings) do
            merged[k] = v
        end
    end
    -- Backward-compatible direct runtime options.
    if type(self.opts.scan_interval) == "number" then
        merged.scan_interval = self.opts.scan_interval
    end
    if type(self.opts.encounter_standoff_seconds) == "number" then
        merged.encounter_standoff_seconds = self.opts.encounter_standoff_seconds
    end
    local cfg, applied, errors = Settings.sanitize(merged)
    self.settings = cfg
    self.settings_applied = applied
    self.settings_errors = errors
    self.scan_interval = cfg.scan_interval
    if applied > 0 or #errors > 0 then
        self:log(string.format("settings: %d applied, %d invalid", applied, #errors))
    end
end

function Runtime:_save_settings(): boolean
    if type(self.hooks.save_settings) ~= "function" then
        return false
    end
    local ok, done = pcall(self.hooks.save_settings, self.settings)
    return ok and done == true
end

function Runtime:_toggle_fists_only(): boolean
    local cfg = Settings.sanitize(self.settings)
    cfg.fists_only_chance = if (cfg.fists_only_chance or 0) > 0 then 0.0 else 1.0
    self.settings = cfg
    local saved = self:_save_settings()
    self:log(string.format("setting fists_only_chance = %.1f (saved=%s)", cfg.fists_only_chance, tostring(saved)))
    return cfg.fists_only_chance >= 1.0
end

function Runtime:_toggle_setting(key: string)
    if Settings.DEFAULTS[key] == nil then
        return
    end
    local next_cfg: any = {}
    for k, v in pairs(self.settings) do
        next_cfg[k] = v
    end
    next_cfg[key] = not (self.settings[key] == true)
    local cfg, applied, errors = Settings.sanitize(next_cfg)
    self.settings = cfg
    self.settings_applied = applied
    self.settings_errors = errors
    self.scan_interval = cfg.scan_interval
    local saved = self:_save_settings()
    self:log(string.format("setting %s = %s (saved=%s)", key, tostring(cfg[key]), tostring(saved)))
end

function Runtime:log(message: string)
    local line = "[evi] " .. message
    self.logs[#self.logs + 1] = line
    local ok = pcall(self.log_fn, line)
    if not ok then
        -- Logging failures are non-critical; keep going.
    end
end

function Runtime:init()
    if self.opts.enable_phone ~= false then
        Phone.attach(self)
        self:log("phone bridge: " .. (if self.phone_attached then "attached" else "unavailable"))
    end
    if self.opts.enable_menu == false then
        return
    end
    local ok, MenuBridge = pcall(require, "menu_bridge")
    if not ok or type(MenuBridge) ~= "table" or type(MenuBridge.new) ~= "function" then
        return
    end
    local bridge = MenuBridge.new()
    local page = bridge:add_menu("enrage_vi", "enRAGE VI", "Nemesis living-world alpha controls.")
    if page ~= nil then
        page:add_action("simulate_assault", "Simulate assault on nearest ped", "Adopt the nearest ped and apply an Assault deed.", function()
            self:queue_action("simulate_assault")
        end)
        page:add_action("simulate_kill", "Simulate killing nearest nemesis", "Apply a Killing deed to the tracked or top nemesis.", function()
            self:queue_action("simulate_kill")
        end)
        page:add_action("simulate_kindness", "Show kindness to top nemesis", "Lower the top nemesis's hate.", function()
            self:queue_action("simulate_kindness")
        end)
        page:add_action("trigger_ambush", "Trigger ambush now", "Force the highest-hate nemesis to come for you.", function()
            self:queue_action("trigger_ambush")
        end)
        page:add_action("advance_day", "Advance world day", "Cool grudges, run faction wars and publish newspapers.", function()
            self:queue_action("advance_day")
        end)
        page:add_action("interrogate", "Interrogate top nemesis", "Ask the top nemesis about their leader.", function()
            self:queue_action("interrogate")
        end)
        page:add_action("message_peace", "Send peace message", "Offer peace to the top nemesis.", function()
            self:queue_action("message_peace")
        end)
        page:add_action("message_threaten", "Send threatening message", "Threaten the top nemesis.", function()
            self:queue_action("message_threaten")
        end)
        page:add_action("recruit", "Recruit top nemesis", "Turn the top nemesis into a recruit.", function()
            self:queue_action("recruit")
        end)
        page:add_action("show_chronicle", "Print chronicle to log", "Write the latest chronicle entries to vise.log.", function()
            self:queue_action("show_chronicle")
        end)
        page:add_action("show_newspaper", "Print local newspaper to log", "Write today's local paper to vise.log.", function()
            self:queue_action("show_newspaper")
        end)
        page:add_action("show_factions", "Print crew status to log", "Write crew leaders, product, cash and wars to vise.log.", function()
            self:queue_action("show_factions")
        end)
        page:add_action("show_hierarchy", "Show crew hierarchy panel", "Open an overlay panel with every crew's chain of command.", function()
            self:queue_action("show_hierarchy")
        end)
        page:add_action("toggle_debug", "Toggle debug overlay (F8)", "Show or hide the records/debug panel.", function()
            self:queue_action("toggle_debug")
        end)
        page:add_action("reset_world", "Reset world", "Start a fresh enRAGE VI world.", function()
            self:queue_action("reset_world")
        end)
        page:add_action("toggle_mask", "Toggle mask", "Hide your face: deeds will not stick unless a witness sees you.", function()
            self:queue_action("toggle_mask")
        end)
        page:add_action("show_xray", "Print X-ray wounds", "Write the top nemesis's wound log to vise.log.", function()
            self:queue_action("show_xray")
        end)
        page:add_action("locate", "Locate top nemesis", "Print the top nemesis's current routine to vise.log.", function()
            self:queue_action("locate")
        end)
        page:add_action("hit_operation", "Hit local gang hideout", "Run a hit on the crew hideout in your current district for product and cash.", function()
            self:queue_action("hit_operation")
        end)
        page:add_action("call_recruit", "Call a recruit", "Spawn a recruited nemesis as your follower.", function()
            self:queue_action("call_recruit")
        end)
        page:add_action("dismiss_companions", "Dismiss companions", "Remove spawned recruits from the world.", function()
            self:queue_action("dismiss_companions")
        end)
        page:add_action("toggle_name_tags", "Toggle in-world name tags", "Show or hide floating names over tracked nemeses.", function()
            self:queue_action("toggle_name_tags")
        end)
        page:add_action("toggle_speech", "Toggle NPC voice reuse", "Play existing ambient voice lines for interactions or keep them silent.", function()
            self:queue_action("toggle_speech")
        end)
        page:add_action("toggle_auto_ambush", "Toggle auto ambush", "Let nemeses trigger ambushes on their own, or only via manual trigger.", function()
            self:queue_action("toggle_auto_ambush")
        end)
        page:add_action("toggle_calm_wanted", "Toggle calm while wanted", "Pause new encounters and prompts while you have a wanted level.", function()
            self:queue_action("toggle_calm_wanted")
        end)
        page:add_action("toggle_fists_only", "Toggle fists-only encounters", "Force standoffs to stay fistfights instead of rolling the fists-only chance.", function()
            self:queue_action("toggle_fists_only")
        end)
    end
    local synced = pcall(function()
        bridge:sync(true)
    end)
    if synced then
        self.bridge = bridge
    end
end

-- ---------------------------------------------------------------------------
-- Persistence
-- ---------------------------------------------------------------------------

function Runtime:_gameui_table(): any?
    -- Tests can inject a fake gameui table through opts.gameui; in game this
    -- resolves to vise.gameui.
    if self.opts.gameui ~= nil then
        return self.opts.gameui
    end
    local v = (vise :: any)
    if type(v) == "table" and type(v.gameui) == "table" then
        return v.gameui
    end
    return nil
end

function Runtime:_gameui_api(): any?
    local g = self:_gameui_table()
    if g == nil then
        return nil
    end
    if type(g.save_get) ~= "function" or type(g.save_set) ~= "function" then
        return nil
    end
    local self_ref = self
    return {
        get = function(name: string): string?
            local ok, gen, payload, flag = pcall(g.save_get, name)
            if not ok or type(gen) ~= "number" then
                self_ref.save_blob_error = "unavailable"
                return nil
            end
            if self_ref.save_gen == nil then
                self_ref.save_gen = gen
            elseif gen ~= self_ref.save_gen then
                self_ref.save_blob_error = "generation_changed"
                return nil
            end
            -- VISE returns generation, nil, "not_read" when the blob read
            -- failed; nil in that case does NOT mean the save has no blob.
            if flag == "not_read" then
                self_ref.save_blob_error = "not_read"
                return nil
            end
            if type(payload) == "string" then
                return payload
            end
            return nil
        end,
        set = function(name: string, payload: string?): (boolean, string?)
            if type(payload) ~= "string" then
                return true, nil
            end
            local gen = self_ref.save_gen
            if type(gen) ~= "number" then
                local okg, g2 = pcall(g.save_get, Persist.BASE_NAME)
                if not okg or type(g2) ~= "number" then
                    return false, "no_generation"
                end
                gen = g2
                self_ref.save_gen = gen
            end
            local ok, result, reason = pcall(g.save_set, name, gen, payload)
            if not ok or result ~= true then
                return false, tostring(reason or result or "save_set_failed")
            end
            return true, nil
        end,
    }
end

function Runtime:_default_load_text(): string?
    local api = self:_gameui_api()
    if api ~= nil then
        self.save_blob_error = nil
        local ok, text, err = pcall(Persist.load, api)
        if ok and type(text) == "string" then
            self.save_backend = "gameui"
            self.load_problem = nil
            self:log(string.format("loaded story-save blob (%d bytes)", #text))
            return text
        end
        -- "empty" means this save has no enRAGE VI world yet. Any other
        -- result means a blob exists but could not be read; remember it so
        -- the new fallback world does not overwrite the old one.
        if not ok then
            self.load_problem = "read_error: " .. tostring(text)
            self:log("story-save blob read failed: " .. tostring(text))
        elseif self.save_blob_error == "not_read" then
            self.load_problem = "not_read"
            self:log("story-save blob read failed: not_read (the save was not read)")
        elseif self.save_blob_error == "generation_changed" then
            self.load_problem = "generation_changed"
            self:log("story-save blob read interrupted by a story save load")
        elseif self.save_blob_error == "unavailable" then
            -- A refused/unavailable save_get is NOT proof that the blob is
            -- absent. Never treat it as a fresh save, or a later successful
            -- read could overwrite the existing world.
            self.load_problem = "unavailable"
            self:log("story-save blob read failed: gameui unavailable")
        elseif self.save_blob_error ~= nil then
            self.load_problem = tostring(self.save_blob_error)
            self:log("story-save blob read failed: " .. tostring(self.save_blob_error))
        elseif err ~= nil and err ~= "empty" then
            self.load_problem = tostring(err)
            self:log("story-save blob read failed: " .. tostring(err))
        end
        -- A working gameui bridge is still the backend for writes even on a fresh save.
        local g = self:_gameui_table()
        if g ~= nil and type(g.save_get) == "function" and type(g.save_set) == "function" then
            self.save_backend = "gameui"
            local gen_ok, gen = pcall(g.save_get, Persist.BASE_NAME)
            if gen_ok and type(gen) == "number" and self.save_gen == nil then
                self.save_gen = gen
            end
            return nil
        end
    end
    self.save_backend = "storage"
    local v = (vise :: any)
    if type(v) == "table" and type(v.storage) == "table" and type(v.storage.get) == "function" then
        local ok, text = pcall(v.storage.get, "enrage_vi_world_text")
        if ok and type(text) == "string" then
            self:log(string.format("loaded storage world (%d bytes)", #text))
            return text
        end
        if not ok then
            self.load_problem = "storage_read_error: " .. tostring(text)
            self:log("storage world read failed: " .. tostring(text))
        end
    end
    return nil
end

function Runtime:_default_save_text(text: string): (boolean, string?)
    if self.save_backend == nil then
        -- Probe lazily without loading an old world into the current one.
        local api = self:_gameui_api()
        local g = self:_gameui_table()
        if api ~= nil and g ~= nil and type(g.save_get) == "function" then
            local ok, gen = pcall(g.save_get, Persist.BASE_NAME)
            if ok and type(gen) == "number" then
                self.save_backend = "gameui"
                if self.save_gen == nil then
                    self.save_gen = gen
                end
            end
        end
        if self.save_backend == nil then
            self.save_backend = "storage"
        end
    end
    if self.save_backend == "gameui" then
        local api = self:_gameui_api()
        if api ~= nil then
            local ok, saved, err = pcall(Persist.save, api, text)
            if ok and saved then
                return true, nil
            end
            local reason = tostring(err or saved or "write_failed")
            self:log("story-save blob write failed: " .. reason)
            -- Do not silently mirror to vise.storage here: the next load
            -- prefers the gameui blob and would read the stale save instead.
            return false, "gameui_save_failed: " .. reason
        end
        return false, "gameui_unavailable"
    end
    local v = (vise :: any)
    if type(v) == "table" and type(v.storage) == "table" and type(v.storage.set) == "function" then
        local ok, result = pcall(v.storage.set, "enrage_vi_world_text", text)
        if ok and result == true then
            return true, nil
        end
    end
    return false, "no_persistence_backend"
end

-- VISE increments the story-save blob generation whenever the player loads a
-- save. Reload the world for that save instead of keeping the old one and
-- failing writes with a stale generation. Returns true when a reload happened.
function Runtime:_refresh_save_generation(): boolean
    if type(self.hooks.save_generation) ~= "function" then
        return false
    end
    local ok, gen = pcall(self.hooks.save_generation)
    if not ok or type(gen) ~= "number" then
        return false
    end
    if self.save_gen == nil then
        self.save_gen = gen
        return false
    end
    if gen == self.save_gen then
        return false
    end
    self:log(string.format("story save changed (generation %s -> %d): reloading world", tostring(self.save_gen), gen))
    self:_start_settle("story save load", math.max(self.settle_seconds, 3.0))
    self:_enter_safety_pause()
    self.loaded = false
    self.world = nil
    self.dirty = false
    self.save_readonly = false
    self.save_disabled = false
    self.load_problem = nil
    self.save_blob_error = nil
    self.save_gen = nil
    self.save_backend = nil
    self.tracked = nil
    self.story_scene = nil
    self.story_scene_recent = nil
    self.panel = nil
    self.name_card = nil
    self.toasts = {}
    self.last_pos = nil
    self.last_hour = nil
    self.last_encounter_attempt = -100.0
    self.save_accum = 0.0
    self.last_save_error = nil
    self.pending_actions = {}
    self:_load_now()
    return true
end

function Runtime:_load_now()
    if self.loaded then
        return
    end
    local text: string? = nil
    if type(self.hooks.load_saved_text) == "function" then
        local ok, loaded = pcall(self.hooks.load_saved_text)
        if ok and type(loaded) == "string" then
            text = loaded
        elseif not ok then
            self.load_problem = "load_hook_error: " .. tostring(loaded)
            self:log("saved world load hook failed: " .. tostring(loaded))
        end
    else
        local ok, loaded = pcall(function()
            return self:_default_load_text()
        end)
        if ok and type(loaded) == "string" then
            text = loaded
        elseif not ok then
            self.load_problem = "load_error: " .. tostring(loaded)
            self:log("saved world load failed: " .. tostring(loaded))
        end
    end
    if text ~= nil then
        local world, err = World.decode(text)
        if world ~= nil then
            self.world = world
            self.loaded = true
            self.dirty = false
            self.load_problem = nil
            self.save_readonly = false
            self:log(string.format("loaded world: day %d, %d records", world.day, #world.record_order))
            return
        end
        self.load_problem = "decode: " .. tostring(err)
        self:log("saved world rejected: " .. tostring(err))
    end
    self.world = World.new({ seed = self.opts.seed or Data.WORLD_SEED })
    self.loaded = true
    self.dirty = true
    if self.load_problem ~= nil then
        -- Fail safe like enRAGE's "keep my world" default: an unreadable
        -- existing save must never be silently replaced by a fresh world.
        self.save_readonly = true
        self:log(string.format(
            "saved world unreadable (%s); running read-only so the existing save is not overwritten (Reset world to start fresh)",
            tostring(self.load_problem)
        ))
    end
    self:log(string.format("new world created: day %d, %d records", self.world.day, #self.world.record_order))
end

function Runtime:flush_save(): (boolean, string?)
    if not self.loaded or self.world == nil then
        return false, "not_loaded"
    end
    if self:_refresh_save_generation() then
        self.save_accum = 0.0
        return false, "story_save_reloaded"
    end
    if self.save_disabled then
        return false, "save_disabled"
    end
    if self.save_readonly then
        return false, "save_readonly"
    end
    local text = World.encode(self.world)
    local saved: boolean = false
    local err: string? = nil
    if type(self.hooks.save_text) == "function" then
        local ok, a, b = pcall(self.hooks.save_text, text)
        if ok then
            saved = a == true
            err = b
        else
            err = tostring(a)
        end
    else
        local ok, a, b = pcall(function()
            return self:_default_save_text(text)
        end)
        if ok then
            saved = a == true
            err = b
        else
            err = tostring(a)
        end
    end
    if saved then
        self.dirty = false
        self.save_accum = 0.0
        self.last_save_error = nil
        return true, nil
    end
    local reason = tostring(err or "save_failed")
    if reason == "no_persistence_backend" and type(self.hooks.save_text) ~= "function" then
        -- Offline/test hosts without game storage: stop retrying instead of log-spamming.
        self.save_disabled = true
        self.dirty = false
        self:log("persistence unavailable in this host; saves disabled")
        return false, reason
    end
    -- Back off for another save interval; log each distinct failure once so a
    -- persistent problem does not write "save failed" on every tick.
    self.save_accum = 0.0
    if self.last_save_error ~= reason then
        self:log("save failed: " .. reason)
        self.last_save_error = reason
    end
    return false, reason
end

-- ---------------------------------------------------------------------------
-- Toasts, cards and actions
-- ---------------------------------------------------------------------------

function Runtime:_toast(text: string?, kind: string?)
    if text == nil or text == "" then
        return
    end
    local list = self.toasts
    list[#list + 1] = { text = text, kind = kind or "info", expires = self.time + 5.0 }
    while #list > 6 do
        table.remove(list, 1)
    end
end

function Runtime:_show_name_card(record: any)
    if record == nil or self:_safety_hold() ~= nil then
        return
    end
    self.name_card = { card = Presenter.name_card(record, self.world, self.current_hour or 12), expires = self.time + 9.0 }
end

function Runtime:_show_person_card(person: any)
    if person == nil or self:_safety_hold() ~= nil then
        return
    end
    self.name_card = { card = Presenter.person_card(person, self.world, self.current_hour or 12), expires = self.time + 9.0 }
end

-- Session feed for proactive signals. Every signal is logged and kept for the
-- GRUDGE PULSE tab; most also raise a toast (callers that already toast pass
-- toast_it = false so the player never sees the same line twice).
function Runtime:_signal(kind: string, title: string, body: string?, toast_it: boolean?)
    if self.world == nil then
        return nil
    end
    self.signal_seq += 1
    local sig = {
        id = self.signal_seq,
        kind = kind,
        title = title,
        body = body or "",
        day = self.world.day,
        hour = math.floor(self.current_hour or 12),
    }
    local list = self.signals
    list[#list + 1] = sig
    while #list > Data.SIGNAL_MAX do
        table.remove(list, 1)
    end
    self:log(string.format("signal [%s] %s%s", kind, title, if body ~= nil and body ~= "" then " - " .. body else ""))
    if toast_it ~= false then
        local danger = kind == "response" or kind == "nemesis" or kind == "witness"
        local text = if body ~= nil and body ~= "" then title .. ": " .. body else title
        self:_toast(text, if danger then "danger" else "info")
    end
    return sig
end

function Runtime:_hint(title: string, body: string)
    -- Never touch the game's native hint box during missions, cutscenes,
    -- fades or while the player has no control: it can replace a mission hint.
    if self:_safety_hold() ~= nil then
        return
    end
    if type(self.hooks.show_hint) == "function" then
        pcall(self.hooks.show_hint, title, body)
    end
end

-- Play one of GTA VI's existing ambient voice contexts on an interacting ped.
-- This reuses the game's own voice acting; when the ped's voice bank has no
-- line for the context the call simply returns false and the subtitle/hint
-- text still covers the interaction.
function Runtime:_speak(ped: string?, kind: string): boolean
    if not self.speech_enabled or self:_safety_hold() ~= nil then
        return false
    end
    if type(ped) ~= "string" or #ped ~= 16 then
        return false
    end
    local context_hash, context_name, source = Speech.context_for(kind)
    if context_hash == nil then
        return false
    end
    self.speech_counter += 1
    local force_id = Speech.next_force_id(self.speech_counter)
    if type(self.hooks.play_speech) == "function" then
        local ok, played = pcall(self.hooks.play_speech, ped, context_hash, force_id)
        if ok and played == true then
            self.last_speech = {
                kind = kind,
                context = context_name,
                context_hash = context_hash,
                source = source,
                force_id = force_id,
                ped = ped,
            }
            self:log(string.format("speech: %s -> %s (%s)", kind, tostring(context_name), tostring(source)))
            return true
        end
    end
    return false
end

function Runtime:_top_alive_record(): any?
    local best: any = nil
    for _, id in ipairs(self.world.record_order) do
        local r = self.world.records[id]
        if r ~= nil and r.status == "alive" then
            if best == nil or r.hate > best.hate or (r.hate == best.hate and r.id < best.id) then
                best = r
            end
        end
    end
    return best
end

function Runtime:_tracked_record(): any?
    if self.tracked == nil or self.tracked.record_id == nil then
        return nil
    end
    return self.world.records[self.tracked.record_id]
end

function Runtime:_tracked_or_top_alive(): any?
    local rec = self:_tracked_record()
    if rec ~= nil and rec.status == "alive" then
        return rec
    end
    return self:_top_alive_record()
end

function Runtime:_is_own_actor(handle: string?): boolean
    if type(handle) ~= "string" or #handle == 0 then
        return false
    end
    if self.player ~= nil and self.player.ped == handle then
        return true
    end
    if self.encounter_handle == handle then
        return true
    end
    for _, h in pairs(self.encounter_ally_handles or {}) do
        if h == handle then
            return true
        end
    end
    for _, comp in pairs(self.companions or {}) do
        if comp ~= nil and comp.handle == handle then
            return true
        end
    end
    return false
end

function Runtime:_ambient_eligible(handle: string?): boolean
    if type(handle) ~= "string" or #handle == 0 then
        return false
    end
    if self:_is_own_actor(handle) then
        return false
    end
    if type(self.hooks.ped_eligible) == "function" then
        local ok, eligible = pcall(self.hooks.ped_eligible, handle)
        if not ok or eligible ~= true then
            return false
        end
    end
    return true
end

function Runtime:_player_in_vehicle(): boolean
    if self.player == nil or type(self.player.ped) ~= "string" then
        return false
    end
    if type(self.hooks.player_in_vehicle) == "function" then
        local ok, in_vehicle = pcall(self.hooks.player_in_vehicle, self.player.ped)
        return ok and in_vehicle == true
    end
    return false
end

function Runtime:_start_settle(reason: string, seconds: number)
    if seconds <= 0 then
        return
    end
    local until_time = self.time + seconds
    if until_time > self.settle_until then
        self.settle_until = until_time
        self.settle_reason = reason
        self:log(string.format("safety gate: settling (%.1fs) after %s", seconds, reason))
    end
end

function Runtime:_poll_settle()
    if self.settle_until > 0.0 and self.time >= self.settle_until then
        if self.settle_reason ~= nil then
            self:log("safety gate: settled (" .. tostring(self.settle_reason) .. ")")
            self.settle_reason = nil
        end
        self.settle_until = 0.0
    end
end

function Runtime:_story_scene_active(): boolean
    local scene = self.story_scene
    if scene == nil then
        return false
    end
    local handle = scene.handle
    local why: string? = nil
    if self.time >= scene.until_time then
        why = "time cap"
    elseif self:_is_own_actor(handle) then
        why = "our actor"
    else
        local h = self.hooks
        local exists = true
        if type(h.ped_exists) == "function" then
            local ok, value = pcall(h.ped_exists, handle)
            exists = ok and value ~= false
        end
        local dead = false
        if type(h.ped_dead) == "function" then
            local ok, value = pcall(h.ped_dead, handle)
            dead = ok and value == true
        end
        local near = true
        if self.player ~= nil and type(h.ped_coords) == "function" then
            local ok, coords = pcall(h.ped_coords, handle)
            if ok and type(coords) == "table" and type(coords.x) == "number" and type(coords.y) == "number" then
                near = dist2d(self.player.x, self.player.y, coords.x, coords.y) <= STORY_SCENE_CLEAR_DISTANCE
            end
        end
        if not exists then
            why = "gone"
        elseif dead then
            why = "dead"
        elseif not near then
            why = "left the area"
        end
    end
    if why ~= nil then
        self.story_scene_recent = handle
        self.story_scene_recent_until = self.time + STORY_SCENE_RECENT_COOLDOWN
        self.story_scene = nil
        self:log("safety gate: story scene over (" .. why .. ")")
        return false
    end
    return true
end

function Runtime:_poll_scripted_scene()
    if self.game_busy or self.mission_active or self.player == nil then
        return
    end
    if self.story_scene ~= nil then
        -- If the scene just ended, wait one poll before looking for a new one.
        self:_story_scene_active()
        return
    end
    local h = self.hooks
    if type(h.nearest_ped) ~= "function" or type(h.ped_mission_entity) ~= "function" then
        return
    end
    local ok, handle = pcall(h.nearest_ped, self.player.x, self.player.y, self.player.z, STORY_SCENE_SCAN_RADIUS)
    if not ok or type(handle) ~= "string" or #handle == 0 then
        return
    end
    if self:_is_own_actor(handle) then
        return
    end
    if self.story_scene_recent == handle and self.time < self.story_scene_recent_until then
        return
    end
    local ok_m, is_mission = pcall(h.ped_mission_entity, handle)
    if not ok_m or is_mission ~= true then
        return
    end
    if type(h.ped_dead) == "function" then
        local ok_d, dead = pcall(h.ped_dead, handle)
        if ok_d and dead == true then
            return
        end
    end
    if type(h.ped_coords) == "function" then
        local ok_c, coords = pcall(h.ped_coords, handle)
        if ok_c and type(coords) == "table" and type(coords.x) == "number" and type(coords.y) == "number" then
            if dist2d(self.player.x, self.player.y, coords.x, coords.y) > STORY_SCENE_SCAN_RADIUS then
                return
            end
        end
    end
    self.story_scene = { handle = handle, until_time = self.time + self.story_scene_seconds }
    -- A scripted scene that appears while an encounter or companions are live
    -- gets the same pause treatment as a mission/cutscene.
    self:_enter_safety_pause()
    self.tracked = nil
    self.name_card = nil
    self:log(string.format(
        "safety gate: story scene nearby (scripted mission entity) - holding new content up to %ds",
        math.floor(self.story_scene_seconds)
    ))
end

function Runtime:_safety_hold(): string?
    if self.game_busy or self.mission_active then
        if self.mission_active or self.busy_reason == "mission" then
            return "mission"
        end
        return "busy"
    end
    if self.story_scene ~= nil and self:_story_scene_active() then
        return "story_scene"
    end
    if self.wanted_hold == true then
        return "wanted"
    end
    if self.interior_hold_active == true then
        return "interior"
    end
    if self.settle_until > self.time then
        return "settling"
    end
    return nil
end

function Runtime:_hold_message(hold: string?): string
    if hold == "story_scene" then
        return "Action paused: a scripted scene is still nearby. Try again once it clears."
    elseif hold == "settling" then
        return "Action paused: settling after the last scene. Try again in a moment."
    elseif hold == "wanted" then
        return "Action paused: you're wanted. Shake the heat first."
    elseif hold == "interior" then
        return "Action paused: find some open air first."
    end
    return "Action paused during mission or cutscene."
end

function Runtime:_enter_safety_pause(dismiss_companions: boolean?)
    if self.world ~= nil and self.world.active_encounter ~= nil then
        self:_finish_encounter("aborted")
    end
    self:_cleanup_encounter_actors()
    local has_companions = self.companion_cast ~= nil or next(self.companions or {}) ~= nil or next(self.companion_pending or {}) ~= nil
    if has_companions and dismiss_companions ~= false then
        self:_cleanup_companions()
        self:log("safety gate: dismissed companions for mission/cutscene")
    end
    self:_remove_prompt()
    self.tracked = nil
    self.ambient_seen = {}
    self.pending_antagonize = false
    self.last_presence_key = ""
    self.encounter_escape = 0.0
    self.encounter_standoff_armed = false
    self.encounter_standoff_until = 0.0
    self.name_card = nil
end

function Runtime:_adopt_tracked_ped(handle: string?): any?
    if handle == nil or self:_safety_hold() ~= nil or not self:_ambient_eligible(handle) then
        return nil
    end
    local model = Data.MODEL_DEFAULT
    if type(self.hooks.ped_model) == "function" then
        local ok, m = pcall(self.hooks.ped_model, handle)
        if ok and type(m) == "string" and #m > 0 then
            model = m
        end
    end
    local rec = World.adopt_ambient(self.world, {
        model = model,
        district_id = self.district_id,
        day = self.world.day,
    })
    if rec ~= nil then
        self.tracked.record_id = rec.id
        self:log(string.format("adopted ambient ped as %s (%s)", rec.name, rec.id))
    end
    return rec
end

-- ---------------------------------------------------------------------------
-- Ambient identity, people registry, greetings and street response
-- ---------------------------------------------------------------------------

function Runtime:_register_ambient_person(handle: string?): any?
    if type(handle) ~= "string" then
        return nil
    end
    local entry = self.ambient_seen[handle]
    if entry == nil or entry.person == nil then
        return nil
    end
    local person = entry.person
    if type(person.id) == "string" and self.world.people ~= nil and self.world.people[person.id] ~= nil then
        return self.world.people[person.id]
    end
    local registered = World.register_person(self.world, person, self.world.day)
    if registered ~= nil then
        if person.linked_record_id ~= nil and registered.linked_record_id == nil then
            registered.linked_record_id = person.linked_record_id
        end
        entry.person = registered
        self.dirty = true
    end
    return registered
end

-- Turns a named street ped into a full nemesis record, keeping the identity
-- the player already saw on the nameplate and card.
function Runtime:_promote_ambient_person(handle: string?): any?
    if type(handle) ~= "string" then
        return nil
    end
    local entry = self.ambient_seen[handle]
    if entry == nil or entry.person == nil then
        return nil
    end
    local person = self:_register_ambient_person(handle)
    if person == nil then
        return nil
    end
    local already = person.linked_record_id ~= nil and self.world.records[person.linked_record_id] ~= nil
    local rec = World.promote_person(self.world, person.id, { day = self.world.day, quiet = true })
    if rec == nil then
        return nil
    end
    self.dirty = true
    entry.person = self.world.people[person.id] or person
    if self.tracked ~= nil and self.tracked.handle == handle then
        self.tracked.record_id = rec.id
    end
    if not already then
        self:log(string.format("promoted person %s -> %s (%s)", entry.person.name, rec.id, rec.name))
        self:_signal("nemesis", entry.person.name .. " is now a nemesis", string.format("A %s %s you crossed in %s.", rec.temper, rec.trade or "local", Data.district(rec.district_id).name))
    end
    return rec
end

function Runtime:_record_for_tracked_handle(handle: string?): any?
    local entry = if type(handle) == "string" then self.ambient_seen[handle] else nil
    if entry ~= nil and entry.person ~= nil then
        local rec = self:_promote_ambient_person(handle)
        if rec ~= nil then
            return rec
        end
    end
    return self:_adopt_tracked_ped(handle)
end

function Runtime:_scan_ambient()
    local h = self.hooks
    if self:_safety_hold() ~= nil or self.player == nil or self.settings.scan_enabled == false then
        self.ambient_seen = {}
        return
    end
    local handles: { string } = {}
    if type(h.nearby_peds) == "function" then
        local ok, list = pcall(h.nearby_peds, self.player.x, self.player.y, self.player.z, Data.SCAN_RADIUS)
        if ok and type(list) == "table" then
            for _, handle in ipairs(list) do
                if type(handle) == "string" and #handle > 0 then
                    handles[#handles + 1] = handle
                end
            end
        end
    end
    if #handles == 0 and type(h.nearest_ped) == "function" then
        local ok_n, nearest = pcall(h.nearest_ped, self.player.x, self.player.y, self.player.z, Data.SCAN_RADIUS)
        if ok_n and type(nearest) == "string" and #nearest > 0 then
            handles[1] = nearest
        end
    end
    local candidates: { any } = {}
    for _, handle in ipairs(handles) do
        if not self:_is_own_actor(handle) and self:_ambient_eligible(handle) then
            local coords: any = nil
            if type(h.ped_coords) == "function" then
                local ok_c, value = pcall(h.ped_coords, handle)
                if ok_c and type(value) == "table" and type(value.x) == "number" and type(value.y) == "number" then
                    coords = value
                end
            end
            local dist: number? = nil
            if coords ~= nil then
                local dx = coords.x - self.player.x
                local dy = coords.y - self.player.y
                dist = math.sqrt(dx * dx + dy * dy)
            end
            if dist == nil or dist <= Data.SCAN_RADIUS then
                local dead = false
                if type(h.ped_dead) == "function" then
                    local ok_d, value = pcall(h.ped_dead, handle)
                    dead = ok_d and value == true
                end
                local fighting = false
                if type(h.ped_in_combat) == "function" then
                    local ok_c, value = pcall(h.ped_in_combat, handle, self.player.ped)
                    fighting = ok_c and value == true
                end
                if not dead and not fighting then
                    candidates[#candidates + 1] = {
                        handle = handle,
                        coords = if coords ~= nil then coords else { x = self.player.x, y = self.player.y, z = self.player.z },
                        dist = if dist ~= nil then dist else 0.0,
                    }
                end
            end
        end
    end
    table.sort(candidates, function(a, b)
        if a.dist ~= b.dist then
            return a.dist < b.dist
        end
        return a.handle < b.handle
    end)
    local seen: any = {}
    local taken: { [string]: boolean } = {}
    for i, c in ipairs(candidates) do
        if i <= Data.SCAN_MAX then
            local entry = self.ambient_seen[c.handle]
            if entry == nil then
                self.person_seq += 1
                local model = Data.MODEL_DEFAULT
                if type(h.ped_model) == "function" then
                    local ok_m, m = pcall(h.ped_model, c.handle)
                    if ok_m and type(m) == "string" and #m > 0 then
                        model = m
                    end
                end
                local seed = math.floor(self.time * 10.0) + self.person_seq * 104729 + self.world.day * 97
                local person = World.make_person(self.world, seed, {
                    district_id = self.district_id,
                    model = model,
                    taken_names = taken,
                })
                entry = { person = person, card = false, first_seen = self.time, handle = c.handle }
                self:log(string.format("named ped: %s, %s %s", person.name, person.temper, person.trade))
            end
            taken[entry.person.name] = true
            entry.dist = c.dist
            entry.pos = c.coords
            entry.last_seen = self.time
            entry.handle = c.handle
            if not entry.card and c.dist <= Data.MEET_CARD_DISTANCE and self.time - self.last_meet_card_time >= 3.0 and self.world.active_encounter == nil then
                entry.card = true
                self.last_meet_card_time = self.time
                self:_show_person_card(entry.person)
                if not World.person_known(entry.person) then
                    self:_signal("meet", "New face: " .. entry.person.name, string.format("%s %s in %s", entry.person.temper, entry.person.trade, Data.district(entry.person.district_id).name))
                end
            end
            seen[c.handle] = entry
        end
    end
    self.ambient_seen = seen
    self:_check_presence()
    self:_check_hideout_proximity()
end

function Runtime:_social_target(max_dist: number?): any?
    local best: any = nil
    local best_d = max_dist or Data.INTERACT_DISTANCE
    if self:_safety_hold() ~= nil then
        return nil
    end
    for handle, entry in pairs(self.ambient_seen) do
        if type(handle) == "string" and entry ~= nil and entry.person ~= nil and not self:_is_own_actor(handle) then
            local d = entry.dist
            if type(d) == "number" and d <= best_d then
                if best == nil or d < best.dist or (d == best.dist and handle < best.handle) then
                    best = { handle = handle, entry = entry, dist = d }
                    best_d = d
                end
            end
        end
    end
    return best
end

function Runtime:_nearby_witness_ids(exclude_handle: string?, max_dist: number?): { string }
    local ids: { string } = {}
    local limit = max_dist or Data.WITNESS_RADIUS
    local handles: { string } = {}
    for handle, _ in pairs(self.ambient_seen) do
        handles[#handles + 1] = handle
    end
    table.sort(handles)
    for _, handle in ipairs(handles) do
        local entry = self.ambient_seen[handle]
        if handle ~= exclude_handle and entry ~= nil and entry.person ~= nil and (entry.dist or 999.0) <= limit then
            local person = self:_register_ambient_person(handle)
            if person ~= nil then
                ids[#ids + 1] = person.id
                if #ids >= Data.WITNESS_MAX then
                    break
                end
            end
        end
    end
    return ids
end

function Runtime:_spread_witnesses(source_name: string?, kind: string, exclude_handle: string?): any?
    if self.world.masked then
        return nil
    end
    local ids = self:_nearby_witness_ids(exclude_handle, Data.WITNESS_RADIUS)
    if #ids == 0 then
        return nil
    end
    local name = source_name or "a local"
    local spread = World.witness_deed(self.world, kind, name, ids, self.world.day)
    if spread ~= nil and (spread.count or 0) > 0 then
        self.dirty = true
        for _, rev in ipairs(spread.record_events or {}) do
            self:_toast(Presenter.toast_for_event(rev, self.world), "danger")
        end
        self:_signal(
            "witness",
            string.format("%d witness%s", spread.count, if spread.count == 1 then "" else "es"),
            string.format("%s saw what you did to %s.", table.concat(spread.witnesses, ", "), name)
        )
        for _, rev in ipairs(spread.record_events or {}) do
            self:log(string.format("witness hate -> %s: %d", tostring(rev.record_name), rev.new_hate or 0))
        end
    end
    return spread
end

function Runtime:_act_greet(handle: string)
    local entry = self.ambient_seen[handle]
    local greet_cooldown = tonumber(self.settings.greet_cooldown) or 4.0
    if entry ~= nil and type(entry.last_greet) == "number" and self.time - entry.last_greet < greet_cooldown then
        return
    end
    local person = self:_register_ambient_person(handle)
    if person == nil then
        return
    end
    local ev = World.greet_person(self.world, person.id, self.world.day)
    if ev == nil then
        return
    end
    if entry ~= nil then
        entry.last_greet = self.time
    end
    self.dirty = true
    self:_toast(Presenter.toast_for_event(ev, self.world), "info")
    self:_speak(handle, "greet")
    self:_show_person_card(person)
    self:log(string.format("greet (prompt): %s -> standing %d (%s)", person.name, ev.standing, ev.disposition))
    self:_signal("greet", "Greeted " .. person.name, string.format("%s, standing %d", ev.disposition, ev.standing), false)
    if ev.known then
        self:_signal("known", person.name .. " knows your face", string.format("%s %s, %s", person.temper, person.trade, ev.disposition), false)
    end
end

function Runtime:_act_antagonize(handle: string)
    if self.time - self.last_antagonize_time < 0.4 then
        return
    end
    local person = self:_register_ambient_person(handle)
    if person == nil then
        return
    end
    self.last_antagonize_time = self.time
    local ev = World.antagonize_person(self.world, person.id, self.world.day)
    if ev == nil then
        return
    end
    self.dirty = true
    self:_toast(Presenter.toast_for_event(ev, self.world), "warn")
    local resp = World.street_response(self.world, person)
    self:_speak(handle, resp.speech or "insult")
    self:_show_person_card(person)
    self:log(string.format("antagonize (F9): %s -> standing %d (%s), response=%s", person.name, ev.standing, ev.disposition, tostring(resp.kind)))
    self:_signal("antagonize", "Antagonized " .. person.name, string.format("%s, standing %d", ev.disposition, ev.standing), false)
    if resp.kind ~= "none" then
        self:_signal("response", "Street response: " .. tostring(resp.kind), resp.text)
        if resp.kind == "square_up" or resp.kind == "call_backup" then
            self:_hint("STREET RESPONSE", resp.text)
        end
    end
    local spread = self:_spread_witnesses(person.name, "antagonize", handle)
    if spread ~= nil and (spread.count or 0) > 0 then
        self:log(string.format("antagonize witnesses: %d", spread.count))
    end
    if ev.hostile then
        local rec = World.promote_person(self.world, person.id, { day = self.world.day, quiet = true, hate = Data.TIER_RESENTFUL })
        if rec ~= nil then
            self:_signal("nemesis", person.name .. " is now a nemesis", string.format("A %s %s who won't let it go.", rec.temper, rec.trade or "local"))
        end
    elseif person.linked_record_id ~= nil then
        local rec = self.world.records[person.linked_record_id]
        if rec ~= nil and rec.status == "alive" then
            World.apply_deed(self.world, { kind = "insult", target_id = rec.id, day = self.world.day, witness = true })
        end
    end
end

function Runtime:_check_presence()
    if self.world == nil then
        return
    end
    local hour = self.current_hour or 12
    local period_idx = if hour < 12 then 1 elseif hour < 18 then 2 else 3
    local key = string.format("%s:%d:%d", tostring(self.district_id), period_idx, self.world.day)
    if key == self.last_presence_key then
        return
    end
    self.last_presence_key = key
    local present = World.people_present(self.world, self.district_id, hour)
    if #present > 0 then
        local first = present[1]
        self:_signal("presence", "Seen around " .. Data.district(self.district_id).name, string.format("%s is %s", first.name, first.text))
    end
end

function Runtime:_check_hideout_proximity()
    if self.world == nil or self.player == nil then
        return
    end
    local prox = World.hideout_proximity(self.world, self.district_id, self.player.x, self.player.y)
    if prox == nil or not prox.in_range then
        return
    end
    local hideout = prox.hideout
    if not hideout.discovered then
        local revealed = World.reveal_hideout(self.world, hideout.id, self.world.day)
        hideout = if revealed ~= nil then revealed else hideout
        self.dirty = true
        self:_signal("hideout", "Hideout found: " .. tostring(hideout.name), string.format("%s crew stash in %s. Open GRUDGE to hit it.", Data.faction(hideout.faction_id).name, Data.district(self.district_id).name))
        self:_hint("HIDEOUT FOUND", string.format("%s - open GRUDGE to plan a hit.", tostring(hideout.name)))
    elseif self.hideout_announce_day ~= self.world.day then
        self.hideout_announce_day = self.world.day
        self:_signal("hideout", string.format("Near %s", tostring(hideout.name)), string.format("%s crew: %d guards, %d product, $%d inside.", Data.faction(hideout.faction_id).name, hideout.guards or 0, hideout.product or 0, hideout.cash or 0))
    end
end

function Runtime:_nearest_ped_handle(): string?
    if self:_safety_hold() ~= nil or self.player == nil or type(self.hooks.nearest_ped) ~= "function" then
        return nil
    end
    local ok, handle = pcall(self.hooks.nearest_ped, self.player.x, self.player.y, self.player.z, 40.0)
    if ok and type(handle) == "string" and #handle > 0 and self:_ambient_eligible(handle) then
        if type(self.hooks.ped_dead) == "function" then
            local ok_d, dead = pcall(self.hooks.ped_dead, handle)
            if ok_d and dead == true then
                return nil
            end
        end
        return handle
    end
    return nil
end

function Runtime:_ensure_target_record(): any?
    local rec = self:_tracked_record()
    if rec ~= nil and rec.status == "alive" then
        return rec
    end
    -- A mask prevents a witnessed deed from sticking; do not create a new
    -- roster record for a nearby ped only for apply_deed to reject it.
    if self.world.masked then
        return self:_top_alive_record()
    end
    local handle = self:_nearest_ped_handle()
    if handle ~= nil then
        if self.tracked == nil or self.tracked.handle ~= handle then
            self.tracked = { handle = handle, assault_logged = false, kill_logged = false }
        end
        local ok, health = pcall(self.hooks.ped_health, handle)
        if ok then
            self.tracked.last_health = health
        end
        local adopted = self:_adopt_tracked_ped(handle)
        if adopted ~= nil then
            self.tracked.handle = handle
            return adopted
        end
    end
    return self:_top_alive_record()
end

function Runtime:_apply_deed_to_record(rec: any?, kind: string)
    if rec == nil then
        self:_toast("No target nemesis available.", "warn")
        self:log("action " .. kind .. " had no target")
        return nil
    end
    local ev = World.apply_deed(self.world, { kind = kind, target_id = rec.id, day = self.world.day, witness = true })
    if ev ~= nil then
        self.dirty = true
        self:_toast(Presenter.toast_for_event(ev, self.world))
        self:_show_name_card(self.world.records[rec.id])
        self:log(string.format("%s -> %s: hate %d (%s)", kind, rec.name, ev.new_hate or 0, tostring(ev.new_tier or "")))
        if self.tracked ~= nil and self.tracked.record_id == rec.id then
            if kind == "assault" then
                self:_speak(self.tracked.handle, "assault_victim")
            elseif kind == "kindness" then
                self:_speak(self.tracked.handle, "kindness")
            end
        end
    elseif self.world.masked then
        self:_toast("Masked: no witness saw your face.", "warn")
    end
    return ev
end

function Runtime:_advance_day()
    local events = World.advance_day(self.world)
    self.dirty = true
    local shown = 0
    for _, ev in ipairs(events) do
        if ev.type ~= "day_advanced" then
            local text = Presenter.toast_for_event(ev, self.world)
            if shown < 3 and text ~= nil then
                self:_toast(text, if ev.type == "war_skirmish" then "danger" else "info")
            end
            if shown < 4 and text ~= nil then
                self:_signal(if ev.type == "war_skirmish" or ev.type == "war_declared" then "war" else "day", string.format("Day %d: %s", self.world.day, ev.type or "news"), text, false)
            end
            shown += 1
        end
    end
    self:_toast(string.format("Day %d. The city moves on.", self.world.day))
    self:_signal("day", string.format("Day %d", self.world.day), "The city moves on; newspapers are out and old faces move on.", false)
    World.forget_people(self.world, self.world.day)
    self.last_presence_key = ""
    self:log(string.format("day advanced to %d (%d events)", self.world.day, #events))
end

function Runtime:_toggle_mask()
    World.set_masked(self.world, not self.world.masked)
    self.dirty = true
    if self.world.masked then
        self:_toast("Mask on: deeds will not stick unless someone sees your face.", "info")
        self:_hint("MASK ON", "No face, no grudge - unless a witness sees you.")
    else
        self:_toast("Mask off: your face is known again.", "info")
    end
    self:log("mask: " .. tostring(self.world.masked))
end

function Runtime:_toggle_speech()
    self.speech_enabled = not self.speech_enabled
    self.dirty = true
    self:_toast(string.format("NPC voice reuse %s.", if self.speech_enabled then "on" else "off"), "info")
    self:log("speech enabled: " .. tostring(self.speech_enabled))
end

function Runtime:_toggle_name_tags()
    self.name_tags_enabled = not self.name_tags_enabled
    self:_toast(string.format("In-world name tags %s.", if self.name_tags_enabled then "on" else "off"), "info")
end

function Runtime:_toggle_debug()
    self.debug_overlay = not self.debug_overlay
end

function Runtime:_open_panel(title: string, lines: { string }, seconds: number?)
    self.panel = { title = title, lines = lines, expires = self.time + (seconds or 15.0) }
end

function Runtime:_action_show_chronicle()
    local lines = Presenter.chronicle_lines(self.world, 15)
    for _, line in ipairs(lines) do
        self:log("CHRONICLE " .. line)
    end
    self:_open_panel("CHRONICLE", lines, 15.0)
    self:_toast("Chronicle opened and written to vise.log")
end

function Runtime:_action_show_newspaper()
    local title, lines = Presenter.newspaper_lines(self.world, self.district_id)
    self:log("NEWS " .. title)
    for _, line in ipairs(lines) do
        self:log("NEWS " .. line)
    end
    self:_open_panel(title, lines, 15.0)
    self:_toast("Local newspaper opened and written to vise.log")
end

function Runtime:_action_show_factions()
    local lines = Presenter.faction_lines(self.world)
    for _, line in ipairs(lines) do
        self:log("FACTION " .. line)
    end
    self:_open_panel("CREWS", Presenter.hierarchy_lines(self.world), 18.0)
    self:_toast("Crew hierarchy opened and written to vise.log")
end

function Runtime:_action_show_hierarchy()
    local lines = Presenter.hierarchy_lines(self.world)
    for _, line in ipairs(lines) do
        self:log("HIERARCHY " .. line)
    end
    self:_open_panel("CREW HIERARCHY", lines, 20.0)
    self:_toast("Crew hierarchy opened")
end

function Runtime:_action_show_xray()
    local rec = self:_tracked_or_top_alive()
    if rec == nil then
        self:_toast("No nemesis to examine.", "warn")
        return
    end
    local summary = World.wound_summary(rec)
    local routine = World.routine_for(rec, self.current_hour or 12)
    self:log(string.format("XRAY %s: %s", rec.name, summary))
    self:_toast(string.format("X-ray %s: %s", rec.name, summary), "info")
    self:_hint("X-RAY", rec.name .. ": " .. summary)
    self:_open_panel("X-RAY - " .. string.upper(rec.name), {
        string.format("Wounds: %s", summary),
        string.format("Scars: %s", if #(rec.scars or {}) > 0 then table.concat(rec.scars, ", ") else "none"),
        string.format("Routine (%s): %s", routine.period, routine.text),
        string.format("Hate %d (%s) | %s %s", rec.hate, Data.tier_name(Data.tier_for_hate(rec.hate)), rec.temper, Data.rank_name(rec.rank)),
    }, 15.0)
end

function Runtime:_action_locate()
    local rec = self:_top_alive_record()
    if rec == nil then
        self:_toast("No living nemesis to locate.", "warn")
        return
    end
    local routine = World.routine_for(rec, self.current_hour or 12)
    self:log(string.format("ROUTINE %s (%s): %s", rec.name, routine.period, routine.text))
    self:_toast(string.format("%s is %s.", rec.name, routine.text), "info")
    self:_hint("ROUTINE", string.format("%s (%s): %s", rec.name, routine.period, routine.text))
    self:_open_panel("ROUTINE - " .. string.upper(rec.name), {
        string.format("Now (%s): %s", routine.period, routine.text),
        string.format("Morning: %s", World.routine_for(rec, 8).text),
        string.format("Afternoon: %s", World.routine_for(rec, 14).text),
        string.format("Night: %s", World.routine_for(rec, 21).text),
        string.format("%s | %s of the %s", rec.name, Data.rank_name(rec.rank), Data.faction(rec.faction_id).name),
    }, 15.0)
end

function Runtime:_hit_hideout(hideout_id: string?): (any?, string?)
    local hideout: any = nil
    if hideout_id ~= nil then
        hideout = World.get_hideout(self.world, hideout_id)
    else
        hideout = World.hideout_for_district(self.world, self.district_id)
        if hideout == nil then
            hideout = World.hideout_for_faction(self.world, Data.district_faction(self.district_id))
        end
    end
    if hideout == nil then
        return nil, if hideout_id ~= nil then "hideout_not_found" else "no_hideout_in_district"
    end
    -- Physical world hook: a local hit needs the player near the hideout's
    -- district anchor. Remote districts are refused outright by the caller.
    if hideout_id == nil and self.player ~= nil then
        local prox = World.hideout_proximity(self.world, self.district_id, self.player.x, self.player.y)
        if prox == nil or not prox.in_range then
            return nil, "too_far_from_hideout"
        end
    end
    local res, err = World.hit_operation(self.world, hideout.id, self.world.day)
    if res ~= nil then
        self.dirty = true
        self:_toast(Presenter.toast_for_event(res, self.world), "danger")
        self:_hint("HIDEOUT HIT", string.format("%s: %d units of product and $%d taken.", res.hideout_name, res.loot_product, res.loot_cash))
        self:log(string.format("HIT %s: +%d product +$%d", res.hideout_name, res.loot_product, res.loot_cash))
    end
    return res, err
end

function Runtime:_action_hit_operation()
    local res, err = self:_hit_hideout(nil)
    if res == nil then
        if err == "no_hideout_in_district" then
            self:_toast("No faction hideout in this district.", "warn")
        elseif err == "too_far_from_hideout" then
            self:_toast("Get closer to the hideout in this district before hitting it.", "warn")
        else
            self:_toast("Operation failed: " .. tostring(err), "warn")
        end
    end
end

function Runtime:_interrogate_record(rec: any, question_id: string?)
    if rec == nil then
        return nil
    end
    local qid = question_id
    if qid == nil then
        local idx = (self.interrogate_index % #Data.INTERROGATION_QUESTIONS) + 1
        self.interrogate_index = idx
        qid = Data.INTERROGATION_QUESTIONS[idx].id
    end
    local res, err = World.interrogate(self.world, rec.id, qid, self.world.day)
    local ped: string? = nil
    if self.encounter_handle ~= nil and self.world.active_encounter ~= nil and self.world.active_encounter.record_id == rec.id then
        ped = self.encounter_handle
    elseif self.tracked ~= nil and self.tracked.record_id == rec.id then
        ped = self.tracked.handle
    end
    if ped ~= nil then
        self:_speak(ped, "interrogate")
    end
    if res ~= nil then
        self.dirty = true
        self:_toast(Presenter.toast_for_event(res, self.world), "info")
        self:_hint("INTERROGATION", rec.name .. ": " .. res.text)
        self:log(string.format("INTERROGATION %s [%s]: %s", rec.name, qid, res.text))
        return res
    end
    self:log("interrogation failed: " .. tostring(err))
    return nil
end

function Runtime:_send_message_to(rec: any, act: string): (any?, string?)
    if rec == nil then
        return nil, "no_target"
    end
    local res, err = World.send_message(self.world, rec.id, act, self.world.day)
    if res == nil then
        return nil, err
    end
    self.dirty = true
    self:_toast(string.format("Message (%s) sent to %s. Hate: %d", act, res.record_name, res.hate), "info")
    self:log("MESSAGE " .. act .. " -> " .. res.record_name .. " hate " .. tostring(res.hate))
    local ped: string? = nil
    if self.encounter_handle ~= nil and self.world.active_encounter ~= nil and self.world.active_encounter.record_id == rec.id then
        ped = self.encounter_handle
    elseif self.tracked ~= nil and self.tracked.record_id == rec.id then
        ped = self.tracked.handle
    end
    if ped ~= nil then
        self:_speak(ped, if act == "peace" then "peace" elseif act == "threaten" then "threaten" else "kindness")
    end
    return res, nil
end

function Runtime:_recruit_record_target(rec: any): (any?, string?)
    if rec == nil then
        return nil, "target_unavailable"
    end
    if self.encounter_handle ~= nil and self.world.active_encounter ~= nil and self.world.active_encounter.record_id == rec.id then
        self:_speak(self.encounter_handle, "spare_recruit")
        self:_cleanup_encounter_actors()
    end
    local res, err = World.recruit_record(self.world, rec.id, self.world.day)
    if res ~= nil then
        self.dirty = true
        self:_toast(Presenter.toast_for_event(res, self.world), "info")
        self:log("RECRUIT " .. res.record_name)
    end
    return res, err
end

-- ---------------------------------------------------------------------------
-- Recruit companions, native interaction prompts, and in-world name tags
-- ---------------------------------------------------------------------------

function Runtime:_default_spawn_companion(rec: any, player: any, on_ready: (string?, string?) -> ()): (boolean, string?)
    if self:_safety_hold() ~= nil then
        return false, "game_busy"
    end
    if self:_player_in_vehicle() then
        return false, "player_in_vehicle"
    end
    if NpcDirector == nil or type(NpcDirector.Director) ~= "table" or type(NpcDirector.Director.new) ~= "function" then
        return false, "npc_director_unavailable"
    end
    if self.companion_cast == nil then
        self.companion_cast = NpcDirector.Director.new({ default_cleanup_mode = "delete" })
    end
    local cast = self.companion_cast
    local model = rec.model or Data.MODEL_DEFAULT
    local x = player.x + 2.0
    local y = player.y + 2.0
    local z = player.z
    local ok, err = pcall(function()
        cast:spawn_async({
            model = model,
            x = x,
            y = y,
            z = z,
            heading = player.heading or 0.0,
            snap_ground = true,
            block_non_temp_events = false,
            mission_entity = true,
            behavior = "none",
            tag = "companion_" .. rec.id,
            timeout_ms = 5000,
        }, function(ped: string?, spawn_err: string?)
            if ped ~= nil then
                if type(self.hooks.on_companion_spawned) == "function" then
                    pcall(self.hooks.on_companion_spawned, ped, player.ped)
                end
                on_ready(ped, nil)
            else
                on_ready(nil, spawn_err or "spawn_failed")
            end
        end)
    end)
    if not ok then
        return false, tostring(err)
    end
    return true, nil
end

function Runtime:_call_recruit(record_id: string?): boolean
    local hold = self:_safety_hold()
    if hold ~= nil then
        self:log("companion spawn blocked: " .. hold)
        self:_toast(self:_hold_message(hold), "warn")
        return false
    end
    if self:_player_in_vehicle() then
        self:log("companion spawn blocked: player_in_vehicle")
        self:_toast("Get out of the vehicle before calling a recruit.", "warn")
        return false
    end
    for _, rid in ipairs(self.world.recruits or {}) do
        if (record_id == nil or rid == record_id) and self.companions[rid] == nil and not self.companion_pending[rid] then
            local rec = self.world.records[rid]
            if rec ~= nil then
                local token = self.companion_token
                local function on_ready(ped: string?, err: string?)
                    if token ~= self.companion_token then
                        return
                    end
                    self.companion_pending[rid] = nil
                    if ped ~= nil then
                        if self.companions[rid] ~= nil then
                            return
                        end
                        local live = self.world ~= nil and self.world.records[rid] or nil
                        if live == nil or live.status ~= "recruited" then
                            self:log("companion spawn ignored: recruit no longer active")
                            return
                        end
                        self.companions[rid] = { record_id = rid, handle = ped }
                        if type(self.hooks.spawn_companion) == "function" then
                            self:_speak(ped, "recruit_spawn")
                        end
                        self:_toast(string.format("%s joins you.", live.name), "info")
                        self:_hint("RECRUIT", string.format("%s is rolling with you.", live.name))
                        self:log("companion spawned: " .. live.name)
                        self.dirty = true
                    else
                        self:_toast(string.format("Could not call %s.", rec.name), "warn")
                        self:log("companion spawn failed: " .. tostring(err))
                    end
                end
                self.companion_pending[rid] = true
                if type(self.hooks.spawn_companion) == "function" then
                    local ok, accepted, err = pcall(self.hooks.spawn_companion, rec, self.player, on_ready)
                    if ok and accepted ~= false then
                        return true
                    end
                    self.companion_pending[rid] = nil
                    self:log("companion hook failed: " .. tostring(err or accepted))
                    return false
                end
                if self.player ~= nil then
                    local ok, accepted, err = pcall(function()
                        return self:_default_spawn_companion(rec, self.player, function(ped: string?, spawn_err: string?)
                            if ped ~= nil and token == self.companion_token then
                                self:_speak(ped, "recruit_spawn")
                            end
                            on_ready(ped, spawn_err)
                        end)
                    end)
                    if ok and accepted == true then
                        return true
                    end
                    self.companion_pending[rid] = nil
                    self:log("default companion spawn failed: " .. tostring(err or accepted))
                    return false
                end
                self.companion_pending[rid] = nil
            end
        end
    end
    self:_toast("No recruit is waiting.", "warn")
    return false
end

function Runtime:_poll_companions()
    if self.game_busy then
        return
    end
    local gone: { string } = {}
    for rid, comp in pairs(self.companions) do
        local alive = true
        if type(self.hooks.ped_alive) == "function" then
            local ok, a = pcall(self.hooks.ped_alive, comp.handle)
            alive = ok and a == true
        elseif type(self.hooks.ped_dead) == "function" then
            local ok, dead = pcall(self.hooks.ped_dead, comp.handle)
            alive = not (ok and dead == true)
        end
        if not alive then
            gone[#gone + 1] = rid
        end
    end
    for _, rid in ipairs(gone) do
        self.companions[rid] = nil
        local rec = self.world.records[rid]
        local name = if rec ~= nil then rec.name else rid
        self:_toast(string.format("%s went down.", name), "danger")
        self:log("companion down: " .. name)
    end
end

function Runtime:_cleanup_companions()
    self.companion_token += 1
    self.companion_pending = {}
    if self.companion_cast ~= nil then
        pcall(function()
            self.companion_cast:cleanup("delete")
        end)
        self.companion_cast = nil
    end
    self.companions = {}
end

function Runtime:_remove_prompt()
    if self.prompt ~= nil then
        if type(self.hooks.prompt_remove) == "function" then
            pcall(self.hooks.prompt_remove, self.prompt.id)
        end
        self.prompt = nil
    end
end

function Runtime:_poll_prompt()
    if self:_safety_hold() ~= nil then
        self.pending_antagonize = false
        self:_remove_prompt()
        return
    end
    if self.pending_antagonize then
        self.pending_antagonize = false
        local active_now = self.world.active_encounter
        if active_now ~= nil and active_now.phase == "standoff" and self.encounter_handle ~= nil then
            self:_encounter_standoff_action("provoke")
        else
            local target = self:_social_target(Data.INTERACT_DISTANCE + 2.5)
            if target ~= nil then
                self:_act_antagonize(target.handle)
            end
        end
    end
    local desired: any = nil
    local active = self.world.active_encounter
    if active ~= nil and self.encounter_handle ~= nil and not self.encounter_spawn_failed and self.player ~= nil then
        local rec = self.world.records[active.record_id]
        if rec ~= nil and rec.status == "alive" then
            local near = true
            if type(self.hooks.ped_coords) == "function" then
                local ok, coords = pcall(self.hooks.ped_coords, self.encounter_handle)
                if ok and type(coords) == "table" then
                    near = dist2d(self.player.x, self.player.y, coords.x, coords.y) <= 8.0
                end
            end
            if near then
                local health: number? = nil
                if type(self.hooks.ped_health) == "function" then
                    local ok_h, value = pcall(self.hooks.ped_health, self.encounter_handle)
                    if ok_h and type(value) == "number" then
                        health = value
                    end
                end
                local kind = "interrogate"
                local text = "INTERROGATE " .. string.upper(rec.name)
                if health ~= nil and health <= (self.opts.recruit_health_threshold or 60) then
                    kind = "spare"
                    text = "SPARE & RECRUIT " .. string.upper(rec.name)
                elseif active.phase == "standoff" and self.settings.talk_down_enabled ~= false then
                    kind = "talk_down"
                    text = "TALK DOWN " .. string.upper(rec.name)
                end
                desired = { kind = kind, handle = self.encounter_handle, record_id = rec.id, text = text }
            end
        end
    end
    if desired == nil and self.settings.greet_enabled ~= false then
        local target = self:_social_target(Data.INTERACT_DISTANCE)
        if target ~= nil then
            local person = target.entry.person
            desired = {
                kind = "greet",
                handle = target.handle,
                record_id = if type(person.id) == "string" then person.id else ("tmp:" .. tostring(person.name)),
                text = "GREET " .. string.upper(tostring(person.name)),
            }
        end
    end
    if desired == nil then
        self:_remove_prompt()
        return
    end
    local same = self.prompt ~= nil
        and self.prompt.handle == desired.handle
        and self.prompt.kind == desired.kind
        and (desired.kind == "greet" or self.prompt.record_id == desired.record_id)
    if not same then
        self:_remove_prompt()
        local id: number? = nil
        if type(self.hooks.prompt_on) == "function" then
            local ok, result = pcall(self.hooks.prompt_on, desired.handle, desired.text)
            if ok and type(result) == "number" then
                id = result
            end
        end
        if id ~= nil then
            self.prompt = { id = id, handle = desired.handle, kind = desired.kind, record_id = desired.record_id, text = desired.text }
            self:log(string.format("prompt shown (%s): %s", desired.kind, desired.text))
        end
        return
    end
    local pressed = false
    if self.prompt ~= nil and type(self.hooks.prompt_pressed) == "function" then
        local ok, value = pcall(self.hooks.prompt_pressed, self.prompt.id)
        pressed = ok and value == true
    end
    if not pressed or self.prompt == nil then
        return
    end
    local p = self.prompt
    if p.kind == "greet" then
        self:_act_greet(p.handle)
        return
    end
    if p.kind == "talk_down" then
        self:_encounter_standoff_action("talk_down")
        return
    end
    local rec = self.world.records[p.record_id]
    if rec == nil then
        self:_remove_prompt()
        return
    end
    if p.kind == "interrogate" then
        self:_interrogate_record(rec, nil)
    elseif p.kind == "spare" then
        self:_speak(self.encounter_handle, "spare_recruit")
        local res, err = World.recruit_record(self.world, rec.id, self.world.day)
        if res ~= nil then
            self.dirty = true
            self:_cleanup_encounter_actors()
            self:_toast(Presenter.toast_for_event(res, self.world), "info")
            self:_hint("RECRUITED", string.format("%s has turned and rides with you.", rec.name))
            self:log("RECRUIT (spare prompt): " .. rec.name)
        else
            self:log("spare prompt failed: " .. tostring(err))
        end
    end
end

function Runtime:_update_world_labels()
    if self:_safety_hold() ~= nil or not self.name_tags_enabled or self.settings.nameplates_enabled == false or type(self.hooks.world_label) ~= "function" then
        return
    end
    local active = self.world.active_encounter
    if active ~= nil and self.encounter_handle ~= nil then
        local rec = self.world.records[active.record_id]
        if rec ~= nil and rec.status == "alive" then
            local label = string.format("%s - %s", rec.name, Data.tier_name(Data.tier_for_hate(rec.hate)))
            pcall(self.hooks.world_label, self.encounter_handle, label)
        end
    end
    if self.tracked ~= nil and self.tracked.handle ~= nil and self.tracked.record_id ~= nil then
        local rec = self.world.records[self.tracked.record_id]
        if rec ~= nil and rec.status == "alive" and (active == nil or self.encounter_handle ~= self.tracked.handle) then
            local label = string.format("%s (%s)", rec.name, Data.tier_name(Data.tier_for_hate(rec.hate)))
            pcall(self.hooks.world_label, self.tracked.handle, label)
        end
    end
    -- Floating nameplates over ordinary named street peds: strangers within
    -- 22 m, known faces within 45 m, nearest first, at most 8 on screen.
    local handles: { string } = {}
    for handle, _ in pairs(self.ambient_seen) do
        if type(handle) == "string" then
            handles[#handles + 1] = handle
        end
    end
    table.sort(handles, function(a, b)
        local da = self.ambient_seen[a].dist or 999.0
        local db = self.ambient_seen[b].dist or 999.0
        if da ~= db then
            return da < db
        end
        return a < b
    end)
    local shown = 0
    for _, handle in ipairs(handles) do
        if shown >= 8 then
            break
        end
        local entry = self.ambient_seen[handle]
        if entry ~= nil and entry.person ~= nil then
            local skip = false
            if active ~= nil and self.encounter_handle == handle then
                skip = true
            end
            if self.tracked ~= nil and self.tracked.handle == handle and self.tracked.record_id ~= nil then
                skip = true
            end
            local d = entry.dist or 999.0
            local limit = if World.person_known(entry.person) then Data.NAMEPLATE_KNOWN_DISTANCE else Data.NAMEPLATE_STRANGER_DISTANCE
            if not skip and d <= limit then
                pcall(self.hooks.world_label, handle, Presenter.person_label(entry.person, self.world))
                shown += 1
            end
        end
    end
end

local SAFETY_BLOCKED_ACTIONS = {
    simulate_assault = true,
    simulate_kill = true,
    simulate_kindness = true,
    trigger_ambush = true,
    call_recruit = true,
}

function Runtime:_process_actions()
    while #self.pending_actions > 0 do
        local action = table.remove(self.pending_actions, 1)
        local name = action.name
        local hold = self:_safety_hold()
        if hold ~= nil and SAFETY_BLOCKED_ACTIONS[name] then
            self.safety_blocks += 1
            self:log("safety gate blocked action: " .. tostring(name) .. " (" .. hold .. ")")
            self:_toast(self:_hold_message(hold), "warn")
        elseif name == "simulate_assault" then
            local rec = self:_ensure_target_record()
            self:_apply_deed_to_record(rec, "assault")
        elseif name == "simulate_kill" then
            local rec = self:_tracked_or_top_alive()
            self:_apply_deed_to_record(rec, "killing")
        elseif name == "simulate_kindness" then
            local rec = self:_tracked_or_top_alive()
            self:_apply_deed_to_record(rec, "kindness")
        elseif name == "trigger_ambush" then
            if self.world.active_encounter ~= nil then
                self:_toast("An encounter is already active.", "warn")
            elseif self:_player_in_vehicle() then
                self.safety_blocks += 1
                self:log("safety gate blocked action: trigger_ambush (player_in_vehicle)")
                self:_toast("Get out of the vehicle before triggering an ambush.", "warn")
            else
                local id = World.select_encounter(self.world, {
                    day = self.world.day,
                    district_id = self.district_id,
                    in_mission = false,
                    allow_any = true,
                })
                if id == nil then
                    local rec = self:_top_alive_record()
                    if rec ~= nil then
                        if rec.hate < Data.TIER_RESENTFUL then
                            rec.hate = Data.TIER_RESENTFUL
                        end
                        id = rec.id
                    end
                end
                if id ~= nil then
                    self:_start_encounter(id)
                else
                    self:_toast("No living record to ambush you.", "warn")
                end
            end
        elseif name == "advance_day" then
            self:_advance_day()
        elseif name == "interrogate" then
            local rec = self:_tracked_or_top_alive()
            if rec ~= nil then
                self:_interrogate_record(rec, nil)
            else
                self:_toast("No one to interrogate.", "warn")
            end
        elseif name == "message_peace" or name == "message_threaten" or name == "message_payoff" then
            local rec = self:_top_alive_record()
            local act = if name == "message_peace" then "peace" elseif name == "message_threaten" then "threaten" else "payoff"
            if rec ~= nil then
                local res, err = self:_send_message_to(rec, act)
                if res == nil then
                    self:_toast("Message failed: " .. tostring(err), "warn")
                end
            else
                self:_toast("No one to message.", "warn")
            end
        elseif name == "recruit" then
            local rec = self:_top_alive_record()
            if rec ~= nil then
                local res, err = self:_recruit_record_target(rec)
                if res == nil then
                    self:_toast("Recruit failed: " .. tostring(err), "warn")
                end
            else
                self:_toast("No one to recruit.", "warn")
            end
        elseif name == "show_chronicle" then
            self:_action_show_chronicle()
        elseif name == "show_newspaper" then
            self:_action_show_newspaper()
        elseif name == "show_factions" then
            self:_action_show_factions()
        elseif name == "show_hierarchy" then
            self:_action_show_hierarchy()
        elseif name == "show_xray" then
            self:_action_show_xray()
        elseif name == "locate" then
            self:_action_locate()
        elseif name == "hit_operation" then
            self:_action_hit_operation()
        elseif name == "toggle_mask" then
            self:_toggle_mask()
        elseif name == "call_recruit" then
            self:_call_recruit()
        elseif name == "dismiss_companions" then
            self:_cleanup_companions()
            self:_toast("Companions dismissed.", "info")
            self:log("companions dismissed")
        elseif name == "toggle_name_tags" then
            self:_toggle_name_tags()
        elseif name == "toggle_speech" then
            self:_toggle_speech()
        elseif name == "toggle_auto_ambush" then
            self:_toggle_setting("auto_ambush")
            self:_toast(string.format("Auto ambush %s.", if self.settings.auto_ambush then "on" else "off"), "info")
        elseif name == "toggle_calm_wanted" then
            self:_toggle_setting("calm_while_wanted")
            if not self.settings.calm_while_wanted then
                self.wanted_hold = false
            end
            self:_toast(string.format("Calm while wanted %s.", if self.settings.calm_while_wanted then "on" else "off"), "info")
        elseif name == "toggle_fists_only" then
            local on = self:_toggle_fists_only()
            self:_toast(string.format("Fists-only encounters %s.", if on then "on" else "off"), "info")
        elseif name == "toggle_debug" then
            self:_toggle_debug()
        elseif name == "reset_world" then
            self:_cleanup_encounter_actors()
            self:_cleanup_companions()
            self.world = World.new({ seed = self.opts.seed or Data.WORLD_SEED })
            self.tracked = nil
            self.ambient_seen = {}
            self.signals = {}
            self.signal_seq = 0
            self.last_presence_key = ""
            self.hideout_announce_day = 0
            self.wanted_hold = false
            self.interior_hold_active = false
            self.encounter_standoff_armed = false
            self.encounter_standoff_until = 0.0
            self.last_encounter_attempt = -100.0
            self.story_scene = nil
            self.story_scene_recent = nil
            self.save_blob_error = nil
            self.last_save_error = nil
            self.dirty = true
            if self.save_readonly then
                self.save_readonly = false
                self.load_problem = nil
                self:log("world reset: save writes re-enabled")
            end
            self:log("world reset")
            self:_toast("enRAGE VI world reset.")
        else
            self:log("unknown action: " .. tostring(name))
        end
    end
end

function Runtime:queue_action(name: string, _payload: any?)
    self.pending_actions[#self.pending_actions + 1] = { name = name }
end

-- ---------------------------------------------------------------------------
-- Encounter lifecycle
-- ---------------------------------------------------------------------------

function Runtime:_cleanup_encounter_actors()
    self.encounter_token += 1
    if self.cast ~= nil then
        pcall(function()
            self.cast:cleanup("delete")
        end)
        self.cast = nil
    end
    self:_remove_prompt()
    self.encounter_handle = nil
    self.encounter_ally_handles = {}
    self.encounter_allies_started = false
    self.encounter_spawn_failed = false
    self.spawn_pending = false
    self.encounter_escape = 0.0
end

-- The world can end an encounter on its own (simulate_kill, advance_day war
-- skirmish, direct World calls). Keep runtime actors in lockstep with the
-- world state so a later encounter cannot orphan the previous cast.
function Runtime:_reconcile_encounter_state()
    if self.world == nil then
        return
    end
    local active = self.world.active_encounter
    if active == nil then
        if self.cast ~= nil or self.encounter_handle ~= nil or self.spawn_pending or next(self.encounter_ally_handles or {}) ~= nil then
            self:_cleanup_encounter_actors()
        end
        return
    end
    local rec = self.world.records[active.record_id]
    if rec == nil or rec.status ~= "alive" then
        self.world.active_encounter = nil
        self:_cleanup_encounter_actors()
    end
end

function Runtime:_default_spawn_ally(ally: any, player: any, on_ready: (string?, string?) -> ()): (boolean, string?)
    if self:_safety_hold() ~= nil then
        return false, "game_busy"
    end
    if self:_player_in_vehicle() then
        return false, "player_in_vehicle"
    end
    if NpcDirector == nil or self.cast == nil then
        return false, "no_encounter_director"
    end
    local offset = 4.0 + (#self.encounter_ally_handles + 1) * 2.0
    local x = player.x + offset
    local y = player.y + 2.0
    local z = player.z
    local model = ally.model or Data.MODEL_DEFAULT
    local cast = self.cast
    local ok, err = pcall(function()
        cast:spawn_async({
            model = model,
            x = x,
            y = y,
            z = z,
            heading = player.heading or 0.0,
            snap_ground = true,
            block_non_temp_events = false,
            mission_entity = true,
            behavior = "none",
            tag = "ally_" .. ally.id,
            timeout_ms = 5000,
        }, function(ped: string?, spawn_err: string?)
            if ped ~= nil then
                if player.ped ~= nil then
                    pcall(NpcDirector.set_combat_target, ped, player.ped)
                end
                on_ready(ped, nil)
            else
                on_ready(nil, spawn_err or "spawn_failed")
            end
        end)
    end)
    if not ok then
        return false, tostring(err)
    end
    return true, nil
end

function Runtime:_spawn_encounter_allies_if_needed()
    local active = self.world.active_encounter
    if active == nil or self.encounter_handle == nil or self.encounter_spawn_failed or self.encounter_allies_started then
        return
    end
    self.encounter_allies_started = true
    local ally_ids = active.ally_ids or {}
    if #ally_ids == 0 then
        return
    end
    local main_rec = self.world.records[active.record_id]
    if main_rec == nil then
        return
    end
    local token = self.encounter_token
    for _, aid in ipairs(ally_ids) do
        local ally = self.world.records[aid]
        if ally ~= nil and ally.status == "alive" then
            local main_id = active.record_id
            local function on_ally(handle: string?, err: string?)
                if handle ~= nil then
                    if token == self.encounter_token and self.world.active_encounter ~= nil and self.world.active_encounter.record_id == main_id then
                        self.encounter_ally_handles[aid] = handle
                        self:log(string.format("encounter ally spawned: %s (%s)", ally.name, aid))
                        self:_speak(handle, "encounter_start")
                    end
                else
                    self:log("encounter ally spawn failed: " .. tostring(err))
                end
            end
            if type(self.hooks.spawn_ally) == "function" then
                local ok = pcall(self.hooks.spawn_ally, main_rec, ally, self.player, on_ally)
                if not ok then
                    self:log("ally hook failed for " .. ally.name)
                end
            elseif self.cast ~= nil and self.player ~= nil then
                pcall(function()
                    self:_default_spawn_ally(ally, self.player, on_ally)
                end)
            end
        end
    end
end

function Runtime:_default_spawn(rec: any, player: any, on_ready: (string?, string?) -> ()): (boolean, string?)
    if self:_safety_hold() ~= nil then
        return false, "game_busy"
    end
    if self:_player_in_vehicle() then
        return false, "player_in_vehicle"
    end
    if NpcDirector == nil or type(NpcDirector.Director) ~= "table" or type(NpcDirector.Director.new) ~= "function" then
        return false, "npc_director_unavailable"
    end
    local cast = NpcDirector.Director.new({ default_cleanup_mode = "delete" })
    self.cast = cast
    local heading = player.heading or 0.0
    local fx = -math.sin(heading)
    local fy = math.cos(heading)
    local x = player.x - fx * 22.0
    local y = player.y - fy * 22.0
    local z = player.z
    local model = rec.model or Data.MODEL_DEFAULT
    local ok, err = pcall(function()
        cast:spawn_async({
            model = model,
            x = x,
            y = y,
            z = z,
            heading = heading,
            snap_ground = true,
            block_non_temp_events = false,
            mission_entity = true,
            behavior = "none",
            tag = rec.id,
            timeout_ms = 5000,
        }, function(ped: string?, spawn_err: string?)
            if ped ~= nil then
                if player ~= nil and player.ped ~= nil then
                    pcall(NpcDirector.set_combat_target, ped, player.ped)
                end
                on_ready(ped, nil)
            else
                on_ready(nil, spawn_err or "spawn_failed")
            end
        end)
    end)
    if not ok then
        return false, tostring(err)
    end
    return true, nil
end

function Runtime:_start_encounter(record_id: string): boolean
    local hold = self:_safety_hold()
    if hold ~= nil then
        self:log("safety gate blocked encounter start (" .. hold .. ")")
        return false
    end
    if self:_player_in_vehicle() then
        self:log("encounter deferred: player in vehicle")
        return false
    end
    local rec = self.world.records[record_id]
    if rec == nil then
        return false
    end
    local backup = 0
    for _ in pairs(self.companions or {}) do
        backup += 1
    end
    local fists_only = World.roll_fists_only(self.world, rec, self.settings.fists_only_chance)
    local started = World.begin_encounter(self.world, record_id, self.world.day, {
        standoff_seconds = self.settings.encounter_standoff_seconds,
        fists_only = fists_only,
        hour = self.current_hour or 12,
        player_backup = backup,
    })
    if started == nil then
        return false
    end
    self.encounter_token += 1
    local token = self.encounter_token
    self.encounter_handle = nil
    self.encounter_ally_handles = {}
    self.encounter_allies_started = false
    self.encounter_spawn_failed = false
    self.spawn_pending = true
    self.encounter_started = self.time
    self.encounter_escape = 0.0
    self.encounter_standoff_until = 0.0
    self.encounter_standoff_armed = false
    self.last_encounter_attempt = self.time
    self.dirty = true
    self:_show_name_card(rec)
    self:_toast(string.format("%s is coming for you in %s.", rec.name, Data.district(rec.district_id).name), "danger")
    self:_hint("ENRAGE VI", started.variant_text or string.format("%s is coming for you in %s.", rec.name, Data.district(rec.district_id).name))
    self:log(string.format("encounter started: %s (%s) in %s", rec.name, rec.id, rec.district_id))
    if started.phase == "standoff" then
        self:log(string.format("encounter standoff: %s - %s (nerve %d %s, variant %s%s)", rec.name, tostring(started.demand_text), started.nerve or 50, World.nerve_state(started.nerve or 50), tostring(started.variant), if started.fists_only then ", fists only" else ""))
    end

    local function on_ready(ped: string?, err: string?)
        if token ~= self.encounter_token then
            return
        end
        if not self.spawn_pending and self.world.active_encounter == nil then
            return
        end
        if ped ~= nil then
            self.encounter_handle = ped
            self.spawn_pending = false
            self.encounter_started = self.time
            self.encounter_spawn_failed = false
            self:log("encounter ped spawned for " .. rec.name)
            self:_speak(ped, "encounter_start")
        else
            self.spawn_pending = false
            self.encounter_spawn_failed = true
            self:log("encounter spawn failed: " .. tostring(err))
        end
    end

    if type(self.hooks.spawn_nemesis) == "function" then
        local ok, result, err = pcall(self.hooks.spawn_nemesis, rec, self.player, on_ready)
        if not ok then
            self.spawn_pending = false
            self.encounter_spawn_failed = true
            self:log("spawn hook error: " .. tostring(result))
            return false
        end
        if result == false then
            self.spawn_pending = false
            self.encounter_spawn_failed = true
            self:log("spawn hook refused: " .. tostring(err))
            return false
        end
        return true
    end
    if self.player == nil then
        self.spawn_pending = false
        self.encounter_spawn_failed = true
        return false
    end
    local ok, accepted, err = pcall(function()
        return self:_default_spawn(rec, self.player, on_ready)
    end)
    if not ok or accepted ~= true then
        self.spawn_pending = false
        self.encounter_spawn_failed = true
        self:log("default spawn failed: " .. tostring(err or accepted))
        return false
    end
    return true
end

function Runtime:_finish_encounter(outcome: string): any?
    local handle_before = self.encounter_handle
    if handle_before ~= nil and (outcome == "survived" or outcome == "escaped" or outcome == "player_died") then
        self:_speak(handle_before, if outcome == "player_died" then "player_died" else "survivor")
    end
    local ev = World.resolve_encounter(self.world, outcome, self.world.day)
    self:_cleanup_encounter_actors()
    self.encounter_standoff_armed = false
    self.encounter_standoff_until = 0.0
    if ev ~= nil then
        self.dirty = true
        local text = Presenter.toast_for_event(ev, self.world)
        self:_toast(text, if outcome == "killed" then "danger" else "info")
        if text ~= nil then
            self:_hint("ENRAGE VI", text)
        end
        self:_signal("encounter", "Encounter: " .. outcome, text, false)
        self:log(string.format("encounter resolved: %s (%s)", outcome, tostring(ev.record_name)))
    end
    return ev
end

-- Handles the standoff prompt action ("talk_down") and F9 ("provoke").
function Runtime:_encounter_standoff_action(action: string)
    if self:_safety_hold() ~= nil then
        return nil
    end
    local active = self.world.active_encounter
    if active == nil or active.phase ~= "standoff" then
        return nil
    end
    local handle = self.encounter_handle
    local ev = if action == "provoke"
        then World.standoff_provoke(self.world, self.world.day)
        else World.standoff_talk(self.world, self.world.day)
    if ev == nil then
        return nil
    end
    self.dirty = true
    if ev.outcome ~= nil then
        if handle ~= nil then
            self:_speak(handle, if ev.outcome == "surrendered" then "thanks" else "bye")
        end
        self:log(string.format("standoff %s: %s -> %s", action, tostring(ev.record_name), tostring(ev.outcome)))
        return self:_finish_encounter(ev.outcome)
    end
    if handle ~= nil then
        self:_speak(handle, "taunt")
    end
    self:_signal("standoff", if action == "provoke" then "Provoked " .. tostring(ev.record_name) else tostring(ev.record_name) .. " won't back down", ev.text)
    self:log(string.format("standoff %s: %s -> %s", action, tostring(ev.record_name), tostring(ev.text)))
    return ev
end

function Runtime:_poll_encounter(step: number)
    self:_reconcile_encounter_state()
    local active = self.world.active_encounter
    if active ~= nil then
        if self.game_busy or self.mission_active or self.story_scene ~= nil then
            self:_finish_encounter("aborted")
            return
        end
        if self.encounter_spawn_failed then
            self:_finish_encounter("aborted")
            return
        end
        if self.encounter_handle ~= nil then
            local alive = true
            if type(self.hooks.ped_alive) == "function" then
                local ok, a = pcall(self.hooks.ped_alive, self.encounter_handle)
                alive = ok and a == true
            elseif type(self.hooks.ped_dead) == "function" then
                local ok, dead = pcall(self.hooks.ped_dead, self.encounter_handle)
                alive = not (ok and dead == true)
            end
            if not alive then
                self:_finish_encounter("killed")
                return
            end
            if active.phase == "standoff" then
                local near = true
                if self.player ~= nil and type(self.hooks.ped_coords) == "function" then
                    local ok_c, coords_c = pcall(self.hooks.ped_coords, self.encounter_handle)
                    if ok_c and type(coords_c) == "table" then
                        near = dist2d(self.player.x, self.player.y, coords_c.x, coords_c.y) <= 12.0
                    end
                end
                if near then
                    if not self.encounter_standoff_armed then
                        self.encounter_standoff_armed = true
                        self.encounter_standoff_until = self.time + (self.settings.encounter_standoff_seconds or 6.0)
                    elseif self.time >= self.encounter_standoff_until then
                        local sev = World.standoff_expire(self.world, self.world.day)
                        if sev ~= nil and sev.outcome ~= nil then
                            self:_speak(self.encounter_handle, "bye")
                            self:log(string.format("standoff expired: %s -> %s", tostring(sev.record_name), tostring(sev.outcome)))
                            self:_finish_encounter(sev.outcome)
                            return
                        elseif sev ~= nil then
                            self:log(string.format("standoff expired: %s -> fight (%s)", tostring(sev.record_name), tostring(sev.text)))
                            self:_signal("standoff", tostring(sev.record_name) .. " makes their move", sev.text, false)
                            self:_speak(self.encounter_handle, "taunt")
                        end
                    end
                end
            end
            if self.player ~= nil and type(self.hooks.ped_coords) == "function" then
                local ok, coords = pcall(self.hooks.ped_coords, self.encounter_handle)
                if ok and type(coords) == "table" then
                    local d = dist2d(self.player.x, self.player.y, coords.x, coords.y)
                    if d > 85.0 then
                        self.encounter_escape += step
                        if self.encounter_escape >= 4.0 then
                            self:_finish_encounter("escaped")
                            return
                        end
                    else
                        self.encounter_escape = 0.0
                    end
                end
            end
            if self.time - self.encounter_started > (self.opts.encounter_timeout or self.settings.encounter_timeout or 120.0) then
                self:_finish_encounter("aborted")
                return
            end
        else
            if self.time - self.encounter_started > (self.opts.spawn_timeout or 10.0) then
                self.spawn_pending = false
                self.encounter_spawn_failed = true
            end
        end
        return
    end
    if self:_safety_hold() ~= nil or self:_player_in_vehicle() then
        return
    end
    if self.settings.auto_ambush == false then
        return
    end
    if self.time - self.last_encounter_attempt < (self.opts.encounter_check_interval or 5.0) then
        return
    end
    self.last_encounter_attempt = self.time
    local id = World.select_encounter(self.world, {
        day = self.world.day,
        district_id = self.district_id,
        in_mission = false,
    })
    if id ~= nil then
        self:_start_encounter(id)
    end
end

-- ---------------------------------------------------------------------------
-- Per-tick polling
-- ---------------------------------------------------------------------------

function Runtime:_poll_ambient(_step: number)
    local h = self.hooks
    if self:_safety_hold() ~= nil or self.player == nil or type(h.nearest_ped) ~= "function" then
        self.tracked = nil
        return
    end
    local ok_n, nearest = pcall(h.nearest_ped, self.player.x, self.player.y, self.player.z, 35.0)
    if not ok_n or type(nearest) ~= "string" or #nearest == 0 or not self:_ambient_eligible(nearest) then
        self.tracked = nil
        return
    end
    if self.tracked == nil or self.tracked.handle ~= nearest then
        -- Skip peds that are already dead or already fighting the player when
        -- first seen (police, mission/random-event enemies, scripted fights).
        local initial_dead = false
        if type(h.ped_dead) == "function" then
            local ok_d, dead = pcall(h.ped_dead, nearest)
            initial_dead = ok_d and dead == true
        end
        if initial_dead then
            self.tracked = nil
            return
        end
        if type(h.ped_in_combat) == "function" then
            local ok_c, fighting = pcall(h.ped_in_combat, nearest, self.player.ped)
            if ok_c and fighting == true then
                self.tracked = nil
                return
            end
        end
        local health: number? = nil
        if type(h.ped_health) == "function" then
            local ok_h, value = pcall(h.ped_health, nearest)
            if ok_h and type(value) == "number" then
                health = value
            end
        end
        self.tracked = {
            handle = nearest,
            health = health,
            assault_logged = false,
            kill_logged = false,
            record_id = nil,
        }
        return
    end
    local tracked = self.tracked
    if not self:_ambient_eligible(tracked.handle) then
        self.tracked = nil
        return
    end
    if type(h.ped_exists) == "function" then
        local ok_e, exists = pcall(h.ped_exists, tracked.handle)
        if ok_e and exists == false then
            self.tracked = nil
            return
        end
    end
    local health: number? = nil
    if type(h.ped_health) == "function" then
        local ok_h, value = pcall(h.ped_health, tracked.handle)
        if ok_h and type(value) == "number" then
            health = value
        end
    end
    local dead = false
    if type(h.ped_dead) == "function" then
        local ok_d, value = pcall(h.ped_dead, tracked.handle)
        dead = ok_d and value == true
    end
    local attributed: boolean? = nil
    if type(h.damaged_by_player) == "function" then
        local ok_b, value = pcall(h.damaged_by_player, tracked.handle, self.player.ped)
        if ok_b and type(value) == "boolean" then
            attributed = value
        end
    end
    local health_drop = health ~= nil and tracked.health ~= nil and health < tracked.health
    local damaged = if attributed == true
        then true
        elseif attributed == false
            then false
            else health_drop
    if damaged and not tracked.assault_logged then
        tracked.assault_logged = true
        local rec = self:_tracked_record()
        if rec == nil and not self.world.masked then
            rec = self:_record_for_tracked_handle(tracked.handle)
        end
        if rec ~= nil then
            local ev = World.apply_deed(self.world, { kind = "assault", target_id = rec.id, day = self.world.day, witness = true })
            if ev ~= nil then
                self.dirty = true
                self:_toast(Presenter.toast_for_event(ev, self.world), "danger")
                self:_show_name_card(self.world.records[rec.id])
                self:log(string.format("game deed assault -> %s: hate %d", rec.name, ev.new_hate or 0))
                self:_speak(tracked.handle, "assault_victim")
                self:_spread_witnesses(rec.name, "assault", tracked.handle)
            elseif self.world.masked then
                self:_toast("Masked: no witness saw your face.", "warn")
                self:log("masked: assault deed ignored")
            end
        end
    end
    local died = dead or (health ~= nil and tracked.health ~= nil and health <= 0 and tracked.health > 0)
    -- An explicit "not damaged by the player" answer blocks adopting a ped
    -- that died from another cause. Once the player has already adopted this
    -- ped, a nearby death still counts as the killing deed.
    if died and not tracked.kill_logged and (attributed ~= false or tracked.record_id ~= nil) then
        tracked.kill_logged = true
        local rec = self:_tracked_record()
        if rec == nil and not self.world.masked then
            rec = self:_record_for_tracked_handle(tracked.handle)
        end
        if rec ~= nil then
            if self.world.masked and rec.status == "alive" then
                -- Already-known people stay dead even when the face is hidden;
                -- only the witnessed killing deed (hate/wounds) is suppressed.
                local death = World.kill_record(self.world, rec.id, "player", self.world.day)
                if death ~= nil then
                    self.dirty = true
                    self:_toast(Presenter.toast_for_event(death, self.world), "danger")
                    self:_show_name_card(self.world.records[rec.id])
                    self:log(string.format("masked: %s died; killing deed ignored", rec.name))
                end
            else
                local ev = World.apply_deed(self.world, { kind = "killing", target_id = rec.id, day = self.world.day, witness = true })
                if ev ~= nil then
                    self.dirty = true
                    self:_toast(Presenter.toast_for_event(ev, self.world), "danger")
                    self:_show_name_card(self.world.records[rec.id])
                    self:log(string.format("game deed killing -> %s", rec.name))
                    self:_spread_witnesses(rec.name, "killing", tracked.handle)
                elseif self.world.masked then
                    self:_toast("Masked: no witness saw your face.", "warn")
                    self:log("masked: killing deed ignored")
                end
            end
        end
    end
    tracked.health = health
end

function Runtime:_poll_game(step: number)
    local h = self.hooks
    self:_refresh_save_generation()
    self:_poll_settle()
    if type(h.mission_active) == "function" then
        local ok, active = pcall(h.mission_active)
        local now_active = ok and active == true
        if now_active ~= self.mission_active then
            self:log("mission active: " .. tostring(now_active))
        end
        self.mission_active = now_active
    end
    local busy_now = self.mission_active
    local busy_reason: string? = if busy_now then "mission" else nil
    if type(h.game_busy) == "function" then
        local ok, active, reason = pcall(h.game_busy)
        if ok and active == true then
            busy_now = true
            if type(reason) == "string" and reason ~= "" then
                busy_reason = reason
            elseif busy_reason == nil then
                busy_reason = "busy"
            end
        end
    end
    if busy_now ~= self.game_busy then
        if busy_now then
            self.game_busy = true
            self.busy_reason = busy_reason or "busy"
            self:log("safety gate: paused (" .. tostring(self.busy_reason) .. ")")
            self:_enter_safety_pause()
        else
            local cleared_from = self.busy_reason or "busy"
            self.game_busy = false
            self.busy_reason = nil
            self:log("safety gate: clear")
            self:_start_settle(cleared_from, self.settle_seconds)
        end
    elseif busy_now then
        local next_reason = busy_reason or self.busy_reason or "busy"
        if next_reason ~= self.busy_reason then
            self:log("safety gate: busy reason " .. tostring(self.busy_reason) .. " -> " .. next_reason)
        end
        self.busy_reason = next_reason
    end
    -- Calm-while-wanted / interior holds (RDR2 CalmWhileWanted parity). These
    -- pause new content and prompts without aborting an encounter in progress,
    -- and release through the standard settle window.
    if type(h.wanted_level) == "function" then
        local ok_w, lvl = pcall(h.wanted_level)
        self.wanted_level = if ok_w and type(lvl) == "number" then math.max(0, math.floor(lvl)) else 0
    else
        self.wanted_level = 0
    end
    local wanted_now = self.settings.calm_while_wanted == true and (self.wanted_level or 0) > 0
    if wanted_now ~= self.wanted_hold then
        self.wanted_hold = wanted_now
        if wanted_now then
            self:log("safety gate: calm hold (wanted " .. tostring(self.wanted_level) .. ")")
        else
            self:log("safety gate: calm clear (wanted)")
            self:_start_settle("wanted", self.settle_seconds)
        end
    end
    if type(h.in_interior) == "function" then
        local ok_i, inside = pcall(h.in_interior)
        self.in_interior = ok_i and inside == true
    else
        self.in_interior = false
    end
    local interior_now = self.settings.interior_hold == true and self.in_interior == true
    if interior_now ~= self.interior_hold_active then
        self.interior_hold_active = interior_now
        if interior_now then
            self:log("safety gate: calm hold (interior)")
        else
            self:log("safety gate: calm clear (interior)")
            self:_start_settle("interior", self.settle_seconds)
        end
    end
    if type(h.get_hour) == "function" then
        local ok, hour = pcall(h.get_hour)
        if ok and type(hour) == "number" then
            if self.last_hour ~= nil and hour < self.last_hour - 12 then
                self:_advance_day()
            end
            self.last_hour = hour
            self.current_hour = hour
        end
    end
    if type(h.get_player) == "function" then
        local ok, player = pcall(h.get_player)
        if ok and type(player) == "table" and type(player.x) == "number" and type(player.y) == "number" then
            self.player = player
            local new_district = Data.nearest_district(player.x, player.y)
            if new_district ~= self.district_id then
                self.district_id = new_district
                self:log("district: " .. Data.district(new_district).name)
            end
            if self.last_pos ~= nil then
                local elapsed = self.time - self.last_pos_time
                local dx = player.x - self.last_pos.x
                local dy = player.y - self.last_pos.y
                local dist = math.sqrt(dx * dx + dy * dy)
                if elapsed > 0 and elapsed <= 1.5 and dist > 200.0 then
                    self:log(string.format("safety gate: world jump %.0fm in %.2fs - clearing transient actors", dist, elapsed))
                    self:_start_settle("fast travel / jump", self.jump_settle_seconds)
                    self.ambient_seen = {}
                    self.last_presence_key = ""
                    self:_enter_safety_pause(false)
                end
            end
            self.last_pos = { x = player.x, y = player.y, z = if type(player.z) == "number" then player.z else 0.0 }
            self.last_pos_time = self.time
        else
            self.player = nil
            self.last_pos = nil
        end
    else
        self.player = nil
        self.last_pos = nil
    end
    if self.player ~= nil then
        self:_poll_scripted_scene()
        self:_poll_ambient(step)
        self:_poll_encounter(step)
        self:_spawn_encounter_allies_if_needed()
    end
    self:_poll_companions()
    -- Cache the hold for the HUD/render thread: get_overlay_state must stay
    -- free of native hook calls because on_hud runs outside the script tick.
    self.display_hold = self:_safety_hold()
end

function Runtime:tick(dt: number)
    if not self.loaded then
        self:_load_now()
    end
    local step = if type(dt) == "number" and dt > 0 and dt < 1.0 then dt else (1.0 / 60.0)
    self.time += step
    -- Drop expired toasts and name card.
    local live: { any } = {}
    for _, t in ipairs(self.toasts) do
        if t.expires > self.time then
            live[#live + 1] = t
        end
    end
    self.toasts = live
    if self.name_card ~= nil and self.name_card.expires <= self.time then
        self.name_card = nil
    end
    if self.panel ~= nil and self.panel.expires <= self.time then
        self.panel = nil
    end
    -- F8 debug toggle, F9 antagonize nearest named ped, F4-style menu bridge.
    if type(self.hooks.pressed_debug) == "function" then
        local ok, pressed = pcall(self.hooks.pressed_debug)
        if ok and pressed == true then
            self.debug_overlay = not self.debug_overlay
        end
    end
    if type(self.hooks.pressed_antagonize) == "function" then
        local ok, pressed = pcall(self.hooks.pressed_antagonize)
        if ok and pressed == true then
            self.pending_antagonize = true
        end
    end
    if self.bridge ~= nil then
        pcall(function()
            self.bridge:poll()
        end)
    end
    local phone_emit = if type(self.hooks.phone_emit) == "function" then self.hooks.phone_emit else nil
    Phone.poll(self, phone_emit)
    self:_process_actions()
    self:_reconcile_encounter_state()
    if self.cast ~= nil then
        pcall(function()
            self.cast:tick(step)
        end)
    end
    if self.companion_cast ~= nil then
        pcall(function()
            self.companion_cast:tick(step)
        end)
    end
    self.scan_accum += step
    if self.scan_accum >= (tonumber(self.settings.scan_interval) or self.scan_interval) then
        self.scan_accum = 0.0
        self:_scan_ambient()
    end
    self:_poll_prompt()
    self:_update_world_labels()
    self.poll_accum += step
    if self.poll_accum >= self.poll_interval then
        self.poll_accum = 0.0
        self:_poll_game(self.poll_interval)
    end
    self.save_accum += step
    if self.dirty and not self.save_readonly and self.save_accum >= self.save_interval then
        self:flush_save()
    end
end

function Runtime:get_overlay_state(): any
    if self.world == nil then
        return {
            debug_overlay = self.debug_overlay,
            toasts = self.toasts,
            name_card = nil,
            debug_lines = { "enRAGE VI loading..." },
        }
    end
    local tracked_name: string? = nil
    local rec = self:_tracked_record()
    if rec ~= nil then
        tracked_name = rec.name
    end
    local companions_count = 0
    for _ in pairs(self.companions) do
        companions_count += 1
    end
    local stranger_count = 0
    for _ in pairs(self.ambient_seen or {}) do
        stranger_count += 1
    end
    local debug_lines = Presenter.debug_lines(self.world, {
        district_id = self.district_id,
        mission_active = self.mission_active,
        tracked_name = tracked_name,
        companions = companions_count,
        speech_enabled = self.speech_enabled,
        prompt_text = if self.prompt ~= nil then self.prompt.text else nil,
        safety_hold = self.display_hold,
        save_readonly = self.save_readonly,
        people = World.people_count(self.world),
        strangers = stranger_count,
        signals = #(self.signals or {}),
        settings_lines = Settings.describe(self.settings),
        wanted_level = self.wanted_level,
    })
    return {
        debug_overlay = self.debug_overlay,
        toasts = self.toasts,
        name_card = if self.name_card ~= nil then self.name_card.card else nil,
        debug_lines = debug_lines,
        panel = self.panel,
        active_encounter = self.world.active_encounter,
    }
end

function Runtime:cleanup(reason: string?)
    Phone.detach(self)
    if reason == "shutdown" then
        -- VISE gives no native/gameui context while the game is closing; the
        -- host owns final teardown, so only detach the phone bridge here.
        return
    end
    self:_cleanup_encounter_actors()
    self:_cleanup_companions()
    if self.loaded and self.dirty then
        self:flush_save()
    end
end

return Runtime
