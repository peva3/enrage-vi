--!strict
-- enRAGE VI phone bridge for the phone-kit GRUDGE app.
-- Pure request/response logic: builds JSON-safe snapshots from the world and
-- dispatches app actions through the runtime. The VISE event transport is
-- attached here but calls are queued and processed inside Runtime:tick so all
-- game/native work still happens on the script tick.

local Data = require("evi_data")
local World = require("evi_world")
local Presenter = require("evi_presenter")

local Phone = {}

Phone.APP_ID = "grudge"
Phone.VERSION = "0.1.0-alpha.6"
Phone.MAX_INBOX = 64

local function copy_list(src: { any }?): { any }
    local out: { any } = {}
    if src == nil then
        return out
    end
    for i = 1, #src do
        local v = src[i]
        if type(v) == "table" then
            local row = {}
            for k, val in pairs(v) do
                row[k] = val
            end
            out[i] = row
        else
            out[i] = v
        end
    end
    return out
end

local function tier_of(hate: number): string
    return Data.tier_name(Data.tier_for_hate(hate))
end

local function record_summary(world: any, rec: any): any
    local active = world.active_encounter
    local fdef = Data.faction(rec.faction_id)
    return {
        id = rec.id,
        name = rec.name,
        temper = rec.temper,
        rank = rec.rank,
        rank_name = Data.rank_name(rec.rank),
        crew_id = rec.faction_id,
        crew_name = fdef.name,
        district_id = rec.district_id,
        district = Data.district(rec.district_id).name,
        hate = rec.hate,
        tier = tier_of(rec.hate),
        stress = rec.stress or 0,
        need = rec.need or "money",
        goal = rec.goal or "climb the ranks",
        status = rec.status,
        source = rec.source or "faction",
        scars = #(rec.scars or {}),
        wounds = #(rec.wounds or {}),
        active = active ~= nil and active.record_id == rec.id,
    }
end

local function routine_info(rec: any, hour: number): any
    local r = World.routine_for(rec, hour)
    return {
        period = r.period,
        spot = r.spot,
        activity = r.activity,
        district_id = r.district_id,
        district = r.district_name,
        text = r.text,
    }
end

local function companion_count(runtime: any): number
    local n = 0
    for _ in pairs(runtime.companions or {}) do
        n += 1
    end
    return n
end

local function local_hideout(runtime: any): any?
    local w = runtime.world
    local h = World.hideout_for_district(w, runtime.district_id)
    if h == nil then
        h = World.hideout_for_faction(w, Data.district_faction(runtime.district_id))
    end
    return h
end

local function settings_snapshot(runtime: any): any
    local w = runtime.world
    return {
        masked = w.masked == true,
        speech_enabled = runtime.speech_enabled == true,
        name_tags_enabled = runtime.name_tags_enabled == true,
        debug_overlay = runtime.debug_overlay == true,
        mission_active = runtime.mission_active == true,
        phone_enabled = runtime.phone_attached == true,
        district_id = runtime.district_id,
        district = Data.district(runtime.district_id).name,
        day = w.day,
        version = Phone.VERSION,
        auto_ambush = (runtime.settings or {}).auto_ambush ~= false,
        calm_while_wanted = (runtime.settings or {}).calm_while_wanted == true,
        fists_only = ((runtime.settings or {}).fists_only_chance or 0) >= 1.0,
        fists_only_chance = (runtime.settings or {}).fists_only_chance or 0,
        standoff_seconds = (runtime.settings or {}).encounter_standoff_seconds or 0,
        talk_down_enabled = (runtime.settings or {}).talk_down_enabled ~= false,
        wanted_level = runtime.wanted_level or 0,
    }
end

function Phone.settings(runtime: any): any
    return settings_snapshot(runtime)
end

local function person_summary(world: any, p: any): any
    return {
        id = p.id,
        name = p.name,
        temper = p.temper,
        trade = p.trade,
        district_id = p.district_id,
        district = Data.district(p.district_id).name,
        standing = p.standing or Data.PERSON_STANDING_NEUTRAL,
        disposition = World.person_disposition(p),
        met = p.met or 0,
        greet = p.greet or 0,
        antagonize = p.antagonize or 0,
        known = World.person_known(p),
        linked_record_id = p.linked_record_id,
        need = p.need or "money",
        goal = p.goal or "get by",
        last_day = p.last_day or world.day,
    }
end

local function people_list(world: any, limit: number?): { any }
    local list: { any } = {}
    for _, pid in ipairs(world.people_order or {}) do
        local p = (world.people or {})[pid]
        if p ~= nil then
            list[#list + 1] = person_summary(world, p)
        end
    end
    table.sort(list, function(a, b)
        if (a.met or 0) ~= (b.met or 0) then
            return (a.met or 0) > (b.met or 0)
        end
        if a.standing ~= b.standing then
            return a.standing < b.standing
        end
        return a.id < b.id
    end)
    if limit ~= nil and #list > limit then
        while #list > limit do
            table.remove(list)
        end
    end
    return list
end

function Phone.people(runtime: any): any
    local w = runtime.world
    return {
        day = w.day,
        district_id = runtime.district_id,
        district = Data.district(runtime.district_id).name,
        people = people_list(w, nil),
    }
end

function Phone.pulse(runtime: any): any
    local w = runtime.world
    local top = Presenter.top_records(w, 5, false)
    local top_out: { any } = {}
    for _, r in ipairs(top) do
        top_out[#top_out + 1] = record_summary(w, r)
    end
    local active = w.active_encounter
    local active_out: any = nil
    if active ~= nil then
        local rec = w.records[active.record_id]
        active_out = {
            record_id = active.record_id,
            record_name = active.record_name or (if rec ~= nil then rec.name else "Unknown"),
            state = active.state or "approaching",
            squad = 1 + #(active.ally_ids or {}),
            hate = if rec ~= nil then rec.hate else 0,
            tier = if rec ~= nil then tier_of(rec.hate) else "Calm",
            phase = active.phase or "approach",
            nerve = active.nerve or 50,
            nerve_state = World.nerve_state(active.nerve or 50),
            demand_kind = active.demand_kind or "",
            demand_text = active.demand_text or "",
            variant = active.variant or "",
            fists_only = active.fists_only == true,
            can_talk_down = active.phase == "standoff" and (runtime.settings or {}).talk_down_enabled ~= false,
        }
    end
    local hideout_total = #(w.hideout_order or {})
    local hideout_found = 0
    for _, hid in ipairs(w.hideout_order or {}) do
        local h = w.hideouts[hid]
        if h ~= nil and h.discovered then
            hideout_found += 1
        end
    end
    local latest: { any } = {}
    local c = w.chronicle or {}
    for i = #c, math.max(1, #c - 3), -1 do
        latest[#latest + 1] = { day = c[i].day, kind = c[i].kind, text = c[i].text }
    end
    local district = Data.district(runtime.district_id)
    local signals_out: { any } = {}
    local sigs = runtime.signals or {}
    for i = #sigs, math.max(1, #sigs - 7), -1 do
        local s = sigs[i]
        if s ~= nil then
            signals_out[#signals_out + 1] = {
                id = s.id,
                kind = s.kind,
                title = s.title,
                body = s.body or "",
                day = s.day,
                hour = s.hour,
            }
        end
    end
    local strangers = 0
    for _ in pairs(runtime.ambient_seen or {}) do
        strangers += 1
    end
    return {
        version = Phone.VERSION,
        day = w.day,
        district_id = runtime.district_id,
        district = district.name,
        mission_active = runtime.mission_active == true,
        encounter_active = active_out ~= nil,
        active_encounter = active_out,
        top = top_out,
        latest = latest,
        signals = signals_out,
        people = people_list(w, 5),
        strangers_nearby = strangers,
        stats = {
            people = World.people_count(w),
            strangers_nearby = strangers,
            records = #(w.record_order or {}),
            alive = World.alive_count(w),
            nemeses = World.nemesis_count(w),
            deaths = (w.stats or {}).deaths or 0,
            promotions = (w.stats or {}).promotions or 0,
            encounters_started = (w.stats or {}).encounters_started or 0,
            encounters_resolved = (w.stats or {}).encounters_resolved or 0,
            hideouts_found = hideout_found,
            hideouts_total = hideout_total,
            recruits = #(w.recruits or {}),
            companions = companion_count(runtime),
            loot_cash = (w.stats or {}).loot_cash or 0,
            loot_product = (w.stats or {}).loot_product or 0,
            standoffs = (w.stats or {}).standoffs or 0,
            talked_downs = (w.stats or {}).talked_downs or 0,
            surrenders = (w.stats or {}).surrenders or 0,
        },
        settings = settings_snapshot(runtime),
    }
end

function Phone.targets(runtime: any): any
    local w = runtime.world
    local list: { any } = {}
    for _, id in ipairs(w.record_order or {}) do
        local rec = w.records[id]
        if rec ~= nil and rec.status == "alive" then
            list[#list + 1] = record_summary(w, rec)
        end
    end
    table.sort(list, function(a, b)
        if a.hate ~= b.hate then
            return a.hate > b.hate
        end
        return a.id < b.id
    end)
    return {
        day = w.day,
        district_id = runtime.district_id,
        district = Data.district(runtime.district_id).name,
        active_record_id = if w.active_encounter ~= nil then w.active_encounter.record_id else nil,
        targets = list,
    }
end

function Phone.target_detail(runtime: any, record_id: any): (any?, string?)
    if type(record_id) ~= "string" then
        return nil, "target id is required"
    end
    local w = runtime.world
    local rec = w.records[record_id]
    if rec == nil then
        return nil, "target not found"
    end
    local base = record_summary(w, rec)
    base.traits = copy_list(rec.traits)
    base.quirk = rec.quirk or ""
    base.trade = rec.trade or ""
    base.faith = rec.faith or ""
    base.family = rec.family or ""
    base.backstory = copy_list(rec.backstory)
    base.scars = {}
    for _, s in ipairs(rec.scars or {}) do
        base.scars[#base.scars + 1] = s
    end
    base.wounds = copy_list(rec.wounds)
    base.truce_until_day = rec.truce_until_day or 0
    base.paid_off = rec.paid_off == true
    base.recruited_day = rec.recruited_day or 0
    base.death_day = rec.death_day or 0
    base.first_day = rec.first_day or 1
    base.last_day = rec.last_day or 1
    base.tracked = runtime.tracked ~= nil and runtime.tracked.record_id == rec.id
    base.relations = {}
    for _, rel in ipairs(rec.relations or {}) do
        local other = w.records[rel.id]
        base.relations[#base.relations + 1] = {
            id = rel.id,
            kind = rel.kind,
            name = if other ~= nil then other.name else rel.id,
            strength = rel.strength or 0,
        }
    end
    base.deeds = {}
    local deeds = rec.deeds or {}
    for i = #deeds, math.max(1, #deeds - 5), -1 do
        local d = deeds[i]
        local def = Data.deed(d.kind)
        base.deeds[#base.deeds + 1] = {
            kind = d.kind,
            label = if def ~= nil then def.label else d.kind,
            day = d.day or 0,
            delta = d.delta or 0,
            note = d.note or "",
        }
    end
    local hour = runtime.current_hour or 12
    base.routine_now = routine_info(rec, hour)
    base.routines = {
        morning = routine_info(rec, 8),
        afternoon = routine_info(rec, 14),
        night = routine_info(rec, 21),
    }
    base.questions = {}
    for _, q in ipairs(Data.INTERROGATION_QUESTIONS) do
        base.questions[#base.questions + 1] = { id = q.id, text = q.text }
    end
    base.can_message = rec.status == "alive"
    base.can_interrogate = rec.status == "alive"
    base.can_recruit = rec.status == "alive"
    return base, nil
end

function Phone.crews(runtime: any): any
    local w = runtime.world
    local crews: { any } = {}
    for _, fid in ipairs(w.faction_order or {}) do
        local f = w.factions[fid]
        local leader = World.faction_leader(w, fid)
        local wars: { string } = {}
        for _, oid in ipairs(w.faction_order or {}) do
            if oid ~= fid and World.faction_at_war(w, fid, oid) then
                wars[#wars + 1] = Data.faction(oid).name
            end
        end
        local roster: { any } = {}
        for rank = 1, 4 do
            local members: { any } = {}
            for _, mid in ipairs((f.roster or {})[rank] or {}) do
                local m = w.records[mid]
                if m ~= nil then
                    members[#members + 1] = {
                        id = m.id,
                        name = m.name,
                        temper = m.temper,
                        hate = m.hate,
                        tier = tier_of(m.hate),
                    }
                end
            end
            roster[#roster + 1] = {
                rank = rank,
                rank_name = Data.rank_name(rank),
                members = members,
            }
        end
        crews[#crews + 1] = {
            id = fid,
            name = f.name or Data.faction(fid).name,
            home = f.home or "",
            home_name = Data.district(f.home).name,
            motto = Data.faction(fid).motto or "",
            agenda = f.agenda or "expand",
            product = f.product or 0,
            cash = f.cash or 0,
            turf = World.faction_territory(w, fid),
            turf_total = #(w.hideout_order or {}),
            leader = if leader ~= nil then leader.name else "",
            leader_id = if leader ~= nil then leader.id else "",
            wars = wars,
            at_war = #wars > 0,
            roster = roster,
        }
    end
    local local_h = local_hideout(runtime)
    local local_id = if local_h ~= nil then local_h.id else nil
    local hideouts: { any } = {}
    for _, hid in ipairs(w.hideout_order or {}) do
        local h = w.hideouts[hid]
        if h ~= nil then
            local owner = Data.faction(h.faction_id)
            local is_local = h.id == local_id
            local discovered = h.discovered == true
            local intel = discovered or is_local
            hideouts[#hideouts + 1] = {
                id = h.id,
                name = h.name,
                owner_id = h.faction_id,
                owner = owner.name,
                district_id = h.district_id,
                district = Data.district(h.district_id).name,
                -- Exact stock/guards are only exposed for discovered hideouts
                -- (the local district hideout is visible for the daily hit).
                product = if intel then (h.product or 0) else 0,
                cash = if intel then (h.cash or 0) else 0,
                guards = if intel then (h.guards or 0) else 0,
                intel = intel,
                discovered = discovered,
                last_hit_day = h.last_hit_day or 0,
                hit_today = (h.last_hit_day or 0) == w.day,
                is_local = is_local,
                can_hit = is_local and (h.last_hit_day or 0) < w.day,
            }
        end
    end
    return {
        day = w.day,
        district_id = runtime.district_id,
        district = Data.district(runtime.district_id).name,
        local_hideout_id = local_id,
        crews = crews,
        hideouts = hideouts,
    }
end

function Phone.wire(runtime: any, district_arg: any): any
    local w = runtime.world
    local did = runtime.district_id
    if type(district_arg) == "string" and Data.DISTRICT_BY_ID[district_arg] ~= nil then
        did = district_arg
    end
    local dist = Data.district(did)
    local paper = (w.newspapers or {})[did]
    local articles: { any } = {}
    local paper_name = dist.paper
    local paper_day = w.day
    if paper ~= nil then
        paper_name = paper.name or paper_name
        paper_day = paper.day or paper_day
        for _, a in ipairs(paper.articles or {}) do
            articles[#articles + 1] = { headline = a.headline or "", text = a.text or "", day = a.day or 0 }
        end
    end
    local districts: { any } = {}
    for _, d in ipairs(Data.DISTRICTS) do
        districts[#districts + 1] = { id = d.id, name = d.name }
    end
    local chronicle: { any } = {}
    local c = w.chronicle or {}
    for i = #c, math.max(1, #c - 19), -1 do
        chronicle[#chronicle + 1] = { day = c[i].day or 0, kind = c[i].kind or "", text = c[i].text or "" }
    end
    local memorials: { any } = {}
    local list = w.memorials or {}
    for i = #list, math.max(1, #list - 19), -1 do
        local m = list[i]
        memorials[#memorials + 1] = {
            id = m.id or "",
            record_name = m.record_name or "",
            district_id = m.district_id or "",
            district = Data.district(m.district_id).name,
            day = m.day or 0,
            done = m.done == true,
        }
    end
    return {
        day = w.day,
        district_id = did,
        district = dist.name,
        paper_name = paper_name,
        paper_day = paper_day,
        articles = articles,
        districts = districts,
        chronicle = chronicle,
        memorials = memorials,
    }
end

function Phone.allies(runtime: any): any
    local w = runtime.world
    local list: { any } = {}
    for _, rid in ipairs(w.recruits or {}) do
        local rec = w.records[rid]
        if rec ~= nil then
            local called = (runtime.companions or {})[rid] ~= nil
            list[#list + 1] = {
                id = rid,
                name = rec.name,
                temper = rec.temper,
                rank_name = Data.rank_name(rec.rank),
                crew_name = Data.faction(rec.faction_id).name,
                district = Data.district(rec.district_id).name,
                hate = rec.hate,
                tier = tier_of(rec.hate),
                called = called,
                can_call = not called,
            }
        end
    end
    return {
        day = w.day,
        district_id = runtime.district_id,
        companions = companion_count(runtime),
        recruits = list,
    }
end

local function action_result(ok: boolean, message: string, kind: string?): any
    return { ok = ok, message = message, kind = kind or (if ok then "info" else "warn") }
end

local function question_exists(qid: any): boolean
    if type(qid) ~= "string" then
        return false
    end
    for _, q in ipairs(Data.INTERROGATION_QUESTIONS) do
        if q.id == qid then
            return true
        end
    end
    return false
end

local function hold_blocked(runtime: any): any?
    local hold: string? = nil
    if type(runtime._safety_hold) == "function" then
        local ok, res = pcall(runtime._safety_hold, runtime)
        if ok and type(res) == "string" then
            hold = res
        end
    elseif runtime.game_busy or runtime.mission_active then
        hold = "busy"
    end
    if hold == nil then
        return nil
    end
    local message = "Action paused during mission or cutscene."
    if hold == "story_scene" then
        message = "Action paused: a scripted scene is still nearby. Try again once it clears."
    elseif hold == "settling" then
        message = "Action paused: settling after the last scene. Try again in a moment."
    end
    return action_result(false, message, "warn")
end

-- Runs on the script tick (through Phone.poll) or directly from offline tests.
function Phone.action(runtime: any, payload: any): any
    if type(payload) ~= "table" or type(payload.action) ~= "string" then
        return action_result(false, "Missing action.", "warn")
    end
    local w = runtime.world
    local action = payload.action
    local record_id = payload.record_id
    runtime:log("phone action: " .. tostring(action) .. (if type(record_id) == "string" then " " .. record_id else ""))
    local rec: any = nil
    if type(record_id) == "string" then
        rec = w.records[record_id]
    end

    if action == "message" then
        local kind = payload.kind
        if kind ~= "peace" and kind ~= "threaten" and kind ~= "payoff" then
            return action_result(false, "Unknown message type.", "warn")
        end
        if rec == nil or rec.status ~= "alive" then
            return action_result(false, "That person is beyond messaging.", "warn")
        end
        local res, err = runtime:_send_message_to(rec, kind)
        if res == nil then
            return action_result(false, "Message failed: " .. tostring(err or "unknown"), "warn")
        end
        return action_result(true, string.format("Message (%s) sent to %s. Hate: %d", kind, res.record_name, res.hate), "info")
    elseif action == "interrogate" then
        if rec == nil or rec.status ~= "alive" then
            return action_result(false, "That person cannot be interrogated.", "warn")
        end
        local qid = payload.question_id
        if not question_exists(qid) then
            return action_result(false, "Unknown question.", "warn")
        end
        local res = runtime:_interrogate_record(rec, qid)
        if res == nil then
            return action_result(false, "No answer.", "warn")
        end
        return { ok = true, message = res.text, kind = "info", text = res.text, question_id = qid }
    elseif action == "recruit" then
        if rec == nil or rec.status ~= "alive" then
            return action_result(false, "That person cannot be recruited.", "warn")
        end
        local res, err = runtime:_recruit_record_target(rec)
        if res == nil then
            return action_result(false, "Recruit failed: " .. tostring(err or "unknown"), "warn")
        end
        return action_result(true, string.format("%s rolls with you now.", res.record_name or rec.name), "info")
    elseif action == "hit_operation" then
        local hid = payload.hideout_id
        if type(hid) == "string" then
            local local_h = local_hideout(runtime)
            if local_h == nil or local_h.id ~= hid then
                return action_result(false, "You can only hit the hideout in your current district.", "warn")
            end
        end
        local res, err = runtime:_hit_hideout(if type(hid) == "string" then hid else nil)
        if res == nil then
            if err == "no_hideout_in_district" then
                return action_result(false, "No crew hideout in this district.", "warn")
            end
            if err == "hideout_not_found" then
                return action_result(false, "Hideout not found.", "warn")
            end
            return action_result(false, "Operation failed: " .. tostring(err or "unknown"), "warn")
        end
        return action_result(true, string.format("Hit %s: +%d product, +$%d.", res.hideout_name, res.loot_product or 0, res.loot_cash or 0), "danger")
    elseif action == "call_recruit" then
        local blocked = hold_blocked(runtime)
        if blocked ~= nil then
            return blocked
        end
        if type(runtime._player_in_vehicle) == "function" and runtime:_player_in_vehicle() then
            return action_result(false, "Get out of the vehicle before calling a recruit.", "warn")
        end
        if type(record_id) == "string" and (runtime.companions or {})[record_id] ~= nil then
            return action_result(false, "They are already rolling with you.", "warn")
        end
        local ok = runtime:_call_recruit(if type(record_id) == "string" then record_id else nil)
        if not ok then
            return action_result(false, "No recruit is waiting.", "warn")
        end
        return action_result(true, "Calling your recruit.", "info")
    elseif action == "dismiss_companions" then
        runtime:_cleanup_companions()
        runtime:_toast("Companions dismissed.", "info")
        runtime:log("companions dismissed")
        return action_result(true, "Companions dismissed.", "info")
    elseif action == "toggle_mask" then
        runtime:_toggle_mask()
        return { ok = true, message = if w.masked then "Mask on: deeds will not stick unless someone sees your face." else "Mask off: your face is known again.", kind = "info", masked = w.masked == true }
    elseif action == "toggle_speech" then
        runtime:_toggle_speech()
        return { ok = true, message = string.format("NPC voice reuse %s.", if runtime.speech_enabled then "on" else "off"), kind = "info", speech_enabled = runtime.speech_enabled == true }
    elseif action == "toggle_name_tags" then
        runtime:_toggle_name_tags()
        return { ok = true, message = string.format("In-world name tags %s.", if runtime.name_tags_enabled then "on" else "off"), kind = "info", name_tags_enabled = runtime.name_tags_enabled == true }
    elseif action == "toggle_debug" then
        runtime:_toggle_debug()
        return { ok = true, message = string.format("Debug overlay %s.", if runtime.debug_overlay then "on" else "off"), kind = "info", debug_overlay = runtime.debug_overlay == true }
    elseif action == "toggle_auto_ambush" then
        runtime:_toggle_setting("auto_ambush")
        return { ok = true, message = string.format("Auto ambush %s.", if runtime.settings.auto_ambush then "on" else "off"), kind = "info", auto_ambush = runtime.settings.auto_ambush == true }
    elseif action == "toggle_calm_wanted" then
        runtime:_toggle_setting("calm_while_wanted")
        if not runtime.settings.calm_while_wanted then
            runtime.wanted_hold = false
        end
        return { ok = true, message = string.format("Calm while wanted %s.", if runtime.settings.calm_while_wanted then "on" else "off"), kind = "info", calm_while_wanted = runtime.settings.calm_while_wanted == true }
    elseif action == "toggle_fists_only" then
        local on = runtime:_toggle_fists_only()
        return { ok = true, message = string.format("Fists-only encounters %s.", if on then "on" else "off"), kind = "info", fists_only = on }
    elseif action == "talk_down" or action == "provoke" then
        local blocked = hold_blocked(runtime)
        if blocked ~= nil then
            return blocked
        end
        local active = w.active_encounter
        if active == nil or active.phase ~= "standoff" then
            return action_result(false, "No standoff is in progress.", "warn")
        end
        if action == "talk_down" and (runtime.settings or {}).talk_down_enabled == false then
            return action_result(false, "Talking down is disabled in settings.", "warn")
        end
        local ev = runtime:_encounter_standoff_action(action)
        if ev == nil then
            return action_result(false, "The standoff could not be resolved.", "warn")
        end
        return action_result(true, tostring(ev.text or "Standoff resolved."), if action == "provoke" then "danger" else "info")
    elseif action == "simulate_assault" or action == "simulate_kill" or action == "simulate_kindness" then
        local blocked = hold_blocked(runtime)
        if blocked ~= nil then
            return blocked
        end
        local target: any = nil
        if action == "simulate_assault" then
            target = runtime:_ensure_target_record()
        elseif type(runtime._tracked_or_top_alive) == "function" then
            target = runtime:_tracked_or_top_alive()
        else
            target = runtime:_tracked_record() or runtime:_top_alive_record()
        end
        local deed = if action == "simulate_assault" then "assault" elseif action == "simulate_kill" then "killing" else "kindness"
        if target == nil then
            return action_result(false, "No target nemesis available.", "warn")
        end
        local ev = runtime:_apply_deed_to_record(target, deed)
        if ev == nil then
            if w.masked then
                return action_result(false, "Masked: no witness saw your face.", "warn")
            end
            return action_result(false, "No effect.", "warn")
        end
        return action_result(true, Presenter.toast_for_event(ev, w) or (Data.deed(deed).label .. " " .. target.name), "info")
    elseif action == "trigger_ambush" then
        if w.active_encounter ~= nil then
            return action_result(false, "An encounter is already active.", "warn")
        end
        local blocked = hold_blocked(runtime)
        if blocked ~= nil then
            return blocked
        end
        if type(runtime._player_in_vehicle) == "function" and runtime:_player_in_vehicle() then
            return action_result(false, "Get out of the vehicle before triggering an ambush.", "warn")
        end
        runtime:queue_action("trigger_ambush")
        return action_result(true, "Ambush triggered.", "danger")
    elseif action == "advance_day" then
        runtime:_advance_day()
        return action_result(true, string.format("Day %d. The city moves on.", w.day), "info")
    elseif action == "reset_world" then
        runtime:queue_action("reset_world")
        return action_result(true, "enRAGE VI world reset.", "info")
    end
    return action_result(false, "Unknown action: " .. tostring(action), "warn")
end

function Phone.handle_call(runtime: any, fn: string, args: any): (boolean, any)
    if runtime == nil or runtime.world == nil then
        return false, "world is not ready"
    end
    local argv = if type(args) == "table" then args else {}
    if fn == "grudge.ping" then
        return true, { ok = true, app = Phone.APP_ID, version = Phone.VERSION }
    elseif fn == "grudge.pulse" then
        return true, Phone.pulse(runtime)
    elseif fn == "grudge.targets" then
        return true, Phone.targets(runtime)
    elseif fn == "grudge.target" then
        local detail, err = Phone.target_detail(runtime, argv[1])
        if detail == nil then
            return false, err or "target not found"
        end
        return true, detail
    elseif fn == "grudge.crews" then
        return true, Phone.crews(runtime)
    elseif fn == "grudge.wire" then
        return true, Phone.wire(runtime, argv[1])
    elseif fn == "grudge.allies" then
        return true, Phone.allies(runtime)
    elseif fn == "grudge.people" then
        return true, Phone.people(runtime)
    elseif fn == "grudge.settings" then
        return true, settings_snapshot(runtime)
    elseif fn == "grudge.action" then
        return true, Phone.action(runtime, argv[1])
    end
    return false, "unknown function: " .. tostring(fn)
end

function Phone.receive(runtime: any, msg: any)
    if type(msg) ~= "table" or runtime.phone_attached ~= true then
        return
    end
    if msg.app ~= Phone.APP_ID or type(msg.fn) ~= "string" or not string.find(msg.fn, "grudge.", 1, true) then
        return
    end
    if type(msg.id) ~= "number" then
        return
    end
    local inbox = runtime.phone_inbox
    if inbox == nil then
        inbox = {}
        runtime.phone_inbox = inbox
    end
    if #inbox >= Phone.MAX_INBOX then
        return
    end
    inbox[#inbox + 1] = { id = msg.id, fn = msg.fn, args = if type(msg.args) == "table" then msg.args else {} }
end

function Phone.attach(runtime: any)
    if runtime.phone_attached then
        return
    end
    runtime.phone_inbox = runtime.phone_inbox or {}
    local v = (vise :: any)
    if type(v) ~= "table" or type(v.events) ~= "table" or type(v.events.on) ~= "function" then
        runtime.phone_attached = false
        return
    end
    runtime.phone_attached = true
    local ok = pcall(function()
        v.events.on("phone_kit.call", function(msg: any)
            Phone.receive(runtime, msg)
        end)
    end)
    if not ok then
        runtime.phone_attached = false
    end
end

function Phone.detach(runtime: any)
    runtime.phone_attached = false
    runtime.phone_inbox = {}
end

-- Drains queued app calls and emits replies. Runs inside Runtime:tick.
-- `emit_fn` is injectable for offline tests.
function Phone.poll(runtime: any, emit_fn: ((any) -> ())?): number
    local inbox = runtime.phone_inbox
    if inbox == nil or #inbox == 0 then
        return 0
    end
    local batch = inbox
    runtime.phone_inbox = {}
    local emit = emit_fn
    if emit == nil then
        local v = (vise :: any)
        if type(v) == "table" and type(v.events) == "table" and type(v.events.emit) == "function" then
            emit = function(payload: any)
                pcall(v.events.emit, "phone_kit.reply", payload)
            end
        end
    end
    local sent = 0
    for _, req in ipairs(batch) do
        local ok, a, b = pcall(Phone.handle_call, runtime, req.fn, req.args)
        local reply: any
        if not ok then
            reply = { id = req.id, ok = false, v = "phone handler error: " .. tostring(a) }
        elseif a == true then
            reply = { id = req.id, ok = true, v = b }
        else
            reply = { id = req.id, ok = false, v = tostring(b or "request failed") }
        end
        if emit ~= nil then
            emit(reply)
            sent += 1
        else
            runtime.phone_last_reply = reply
        end
    end
    return sent
end

return Phone
