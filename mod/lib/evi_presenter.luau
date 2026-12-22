--!strict
-- Pure presentation helpers for enRAGE VI: name cards, toasts, newspapers,
-- chronicle and debug text. No game calls.

local Data = require("evi_data")
local World = require("evi_world")

local Presenter = {}

function Presenter.record_lines(record: any, world: any?, hour: number?): { string }
    local faction = Data.faction(record.faction_id)
    local district = Data.district(record.district_id)
    local tier = Data.tier_name(Data.tier_for_hate(record.hate))
    local mood = Data.temper(record.temper)
    local lines: { string } = {}
    lines[1] = string.format("%s %s of the %s", record.temper, Data.rank_name(record.rank), faction.name)
    lines[2] = string.format("%s | %s | %s", record.traits[1] or "?", record.traits[2] or "?", record.quirk or "?")
    lines[3] = string.format("%s | %s | hate %d (%s)", district.name, record.trade or "worker", record.hate, tier)
    lines[4] = mood.description
    lines[#lines + 1] = string.format("Needs: %s | Stress: %d/%d | Goal: %s", record.need or "money", record.stress or 0, Data.MAX_STRESS, record.goal or "climb the ranks")
    if #record.scars > 0 then
        lines[#lines + 1] = "Scars: " .. table.concat(record.scars, ", ")
    end
    local wounds = record.wounds or {}
    if #wounds > 0 then
        lines[#lines + 1] = "X-ray: " .. World.wound_summary(record)
    end
    local routine = World.routine_for(record, hour or 12)
    lines[#lines + 1] = string.format("Routine (%s): %s", routine.period, routine.text)
    if record.status ~= "alive" then
        lines[#lines + 1] = "Status: " .. record.status
    end
    return lines
end

function Presenter.name_card(record: any, world: any, hour: number?): any
    return {
        id = record.id,
        title = record.name,
        subtitle = string.format("%s %s of the %s", record.temper, Data.rank_name(record.rank), Data.faction(record.faction_id).name),
        lines = Presenter.record_lines(record, world, hour),
    }
end

-- First-meeting / known-face card for a person in the people registry.
function Presenter.person_card(person: any, world: any, hour: number?): any
    local district = Data.district(person.district_id)
    local traits = person.traits or {}
    local lines: { string } = {}
    lines[1] = string.format("%s %s | %s | %s", person.temper, person.trade or "worker", traits[1] or "?", traits[2] or "?")
    lines[2] = string.format("%s | %s", district.name, person.quirk or "?")
    if type(person.family) == "string" and person.family ~= "" then
        lines[3] = string.format("Family: %s | Needs: %s", person.family, person.need or "money")
    else
        lines[3] = string.format("Needs: %s | Goal: %s", person.need or "money", person.goal or "get by")
    end
    local disposition = World.person_disposition(person)
    if World.person_known(person) then
        lines[#lines + 1] = string.format("%s (standing %d, met %d time%s)", disposition, person.standing or Data.PERSON_STANDING_NEUTRAL, person.met or 0, if (person.met or 0) == 1 then "" else "s")
        person.rank = person.rank or 4
        local routine = World.routine_for(person, hour or 12)
        lines[#lines + 1] = string.format("Routine (%s): %s", routine.period, routine.text)
    else
        lines[#lines + 1] = "A stranger on the street."
    end
    lines[#lines + 1] = "Prompt: greet | F9: antagonize"
    return {
        id = person.id,
        title = person.name,
        subtitle = string.format("%s %s in %s", person.temper, person.trade or "worker", district.name),
        lines = lines,
    }
end

-- Compact floating nameplate text.
function Presenter.person_label(person: any, _world: any?): string
    local name = person.name or "Stranger"
    if World.person_known(person) then
        return string.format("%s - %s (%s)", name, tostring(person.trade or "local"), World.person_disposition(person))
    end
    return string.format("%s - %s", name, tostring(person.trade or "local"))
end

function Presenter.toast_for_event(ev: any, world: any?): string?
    if ev == nil then
        return nil
    end
    local t = ev.type
    if t == "deed" then
        local def = Data.deed(ev.kind)
        local verb = if def ~= nil then def.label else ev.kind
        if ev.new_tier ~= nil and ev.old_tier ~= nil and ev.new_tier ~= ev.old_tier then
            return string.format("%s: %s -> %s (hate %d)", ev.record_name or "Nemesis", ev.old_tier, ev.new_tier, ev.new_hate or 0)
        end
        if ev.delta ~= nil then
            local sign = if ev.delta >= 0 then "+" else ""
            return string.format("%s %s: hate %s%d -> %d", verb, ev.record_name or "nemesis", sign, ev.delta, ev.new_hate or 0)
        end
        return string.format("%s: %s", verb, ev.record_name or "nemesis")
    elseif t == "death" then
        return string.format("%s is dead.", ev.record_name or "A nemesis")
    elseif t == "promotion" then
        return string.format("%s rises to %s.", ev.record_name or "Someone", Data.rank_name(ev.rank or 4))
    elseif t == "encounter_resolved" then
        if ev.outcome == "killed" then
            return string.format("You killed %s.", ev.record_name or "your nemesis")
        elseif ev.outcome == "survived" then
            return string.format("%s survived and will remember you.", ev.record_name or "Your nemesis")
        elseif ev.outcome == "escaped" then
            return string.format("%s escaped.", ev.record_name or "Your nemesis")
        elseif ev.outcome == "player_died" then
            return string.format("%s got the better of you.", ev.record_name or "Your nemesis")
        elseif ev.outcome == "talked_down" then
            return string.format("%s backed down after a standoff.", ev.record_name or "Your nemesis")
        elseif ev.outcome == "backed_down" then
            return string.format("%s lost their nerve and walked away.", ev.record_name or "Your nemesis")
        elseif ev.outcome == "surrendered" then
            if (ev.loot_cash or 0) > 0 or (ev.loot_product or 0) > 0 then
                return string.format("%s surrendered: +$%d, +%d product.", ev.record_name or "Your nemesis", ev.loot_cash or 0, ev.loot_product or 0)
            end
            return string.format("%s surrendered.", ev.record_name or "Your nemesis")
        end
        return string.format("%s slipped away.", ev.record_name or "Your nemesis")
    elseif t == "war_skirmish" then
        return string.format("Gang war: %s was killed.", ev.record_name or "A soldier")
    elseif t == "operation_hit" then
        return string.format("Hit %s: +%d product, +$%d.", ev.hideout_name or "a hideout", ev.loot_product or 0, ev.loot_cash or 0)
    elseif t == "hideout_seized" then
        return string.format("%s took over %s.", Data.faction(ev.to_faction_id or "").name, ev.hideout_name or "a hideout")
    elseif t == "memorial" then
        return string.format("Street memorial for %s in %s.", ev.record_name or "a fallen local", Data.district(ev.district_id).name)
    elseif t == "war_declared" then
        return ev.text or "War declared."
    elseif t == "recruit" then
        return string.format("%s rolls with you now.", ev.record_name or "A new recruit")
    elseif t == "message" then
        return string.format("Message sent to %s (%s).", ev.record_name or "nemesis", tostring(ev.action))
    elseif t == "interrogation" then
        return string.format("%s: %s", ev.record_name or "Suspect", ev.text or "")
    elseif t == "greet" then
        return string.format("Greeted %s (%s, standing %d).", ev.person_name or "a local", ev.disposition or "Neutral", ev.standing or 0)
    elseif t == "antagonize" then
        return string.format("Antagonized %s (%s, standing %d).", ev.person_name or "a local", ev.disposition or "Wary", ev.standing or 0)
    elseif t == "witness_spread" then
        if (ev.count or 0) <= 0 then
            return nil
        end
        return string.format("%d witness%s saw what you did to %s.", ev.count, if ev.count == 1 then "" else "es", ev.source_name or "them")
    elseif t == "street_response" then
        return ev.text
    elseif t == "standoff" then
        return ev.text
    elseif t == "day_advanced" then
        return string.format("Day %d.", ev.day or 0)
    end
    return nil
end

function Presenter.newspaper_text(world: any, district_id: string): string
    local paper = world.newspapers[district_id]
    local district = Data.district(district_id)
    if paper == nil then
        return string.format("%s - no edition yet (day %d)", district.paper, world.day)
    end
    local lines: { string } = {}
    lines[#lines + 1] = string.format("THE %s - Day %d", string.upper(paper.name), paper.day)
    lines[#lines + 1] = string.rep("-", 42)
    for _, a in ipairs(paper.articles) do
        lines[#lines + 1] = "> " .. a.headline
        lines[#lines + 1] = "  " .. a.text
    end
    return table.concat(lines, "\n")
end

function Presenter.newspaper_lines(world: any, district_id: string): (string, { string })
    local paper = world.newspapers[district_id]
    local district = Data.district(district_id)
    local title = if paper ~= nil then string.format("THE %s - DAY %d", string.upper(paper.name), paper.day) else string.upper(district.paper)
    local lines: { string } = {}
    if paper == nil then
        lines[1] = "No edition yet."
        return title, lines
    end
    for _, a in ipairs(paper.articles or {}) do
        lines[#lines + 1] = "> " .. a.headline
        local text = string.format("  %s", a.text or "")
        if #text > 86 then
            -- simple word wrap at ~86 chars
            local words = string.split(text, " ")
            local cur = ""
            for _, w in ipairs(words) do
                if #cur + #w + 1 > 86 and cur ~= "" then
                    lines[#lines + 1] = cur
                    cur = w
                else
                    cur = if cur == "" then w else cur .. " " .. w
                end
            end
            if cur ~= "" then
                lines[#lines + 1] = cur
            end
        else
            lines[#lines + 1] = text
        end
    end
    return title, lines
end

function Presenter.hierarchy_lines(world: any): { string }
    local lines: { string } = {}
    for _, fid in ipairs(world.faction_order or {}) do
        local f = world.factions[fid]
        local wars: { string } = {}
        for _, oid in ipairs(world.faction_order) do
            if oid ~= fid and World.faction_at_war(world, fid, oid) then
                wars[#wars + 1] = Data.faction(oid).name
            end
        end
        lines[#lines + 1] = string.format(
            "%s  |  agenda %s  |  turf %d/%d  |  product %d  |  $%d%s",
            f.name,
            f.agenda or "expand",
            World.faction_territory(world, fid),
            #(world.hideout_order or {}),
            f.product,
            f.cash,
            if #wars > 0 then "  |  WAR: " .. table.concat(wars, ", ") else ""
        )
        for rank = 1, 4 do
            local ids = (f.roster and f.roster[rank]) or {}
            if #ids == 0 then
                lines[#lines + 1] = string.format("  [%s] (vacant)", Data.rank_name(rank))
            else
                for _, id in ipairs(ids) do
                    local r = world.records[id]
                    if r ~= nil then
                        lines[#lines + 1] = string.format("  [%s] %s - %s, hate %d (%s)", Data.rank_name(rank), r.name, r.temper, r.hate, Data.tier_name(Data.tier_for_hate(r.hate)))
                    end
                end
            end
        end
    end
    return lines
end

function Presenter.chronicle_lines(world: any, limit: number?): { string }
    local max = limit or 12
    local out: { string } = {}
    local c = world.chronicle
    local start = math.max(1, #c - max + 1)
    for i = start, #c do
        local e = c[i]
        out[#out + 1] = string.format("[D%d] %s", e.day, e.text)
    end
    return out
end

function Presenter.top_records(world: any, limit: number?, include_dead: boolean?): { any }
    local list: { any } = {}
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and (include_dead or r.status == "alive") then
            list[#list + 1] = r
        end
    end
    table.sort(list, function(a, b)
        if a.hate ~= b.hate then
            return a.hate > b.hate
        end
        return a.id < b.id
    end)
    local out: { any } = {}
    for i = 1, math.min(limit or 8, #list) do
        out[i] = list[i]
    end
    return out
end

function Presenter.debug_lines(world: any, ctx: any?): { string }
    local c = ctx or {}
    local lines: { string } = {}
    local district = Data.district(c.district_id)
    lines[#lines + 1] = string.format("enRAGE VI  |  Day %d  |  %s", world.day, district.name)
    lines[#lines + 1] = string.format(
        "Records %d  Alive %d  Nemeses %d  Deaths %d  Promotions %d  Encounters %d/%d",
        #world.record_order,
        World.alive_count(world),
        World.nemesis_count(world),
        world.stats.deaths or 0,
        world.stats.promotions or 0,
        world.stats.encounters_started or 0,
        world.stats.encounters_resolved or 0
    )
    if c.mission_active then
        lines[#lines + 1] = "MISSION ACTIVE - encounters paused"
    end
    if type(c.safety_hold) == "string" and c.safety_hold ~= "" then
        lines[#lines + 1] = "SAFETY HOLD: " .. c.safety_hold .. " - spawning and adoption paused"
    end
    if c.save_readonly == true then
        lines[#lines + 1] = "SAVE READ-ONLY - saved world unreadable; existing save kept"
    end
    local hideouts_total = #(world.hideout_order or {})
    local hideouts_found = 0
    for _, cid in ipairs(world.hideout_order or {}) do
        local hideout = world.hideouts[cid]
        if hideout ~= nil and hideout.discovered then
            hideouts_found += 1
        end
    end
    lines[#lines + 1] = string.format(
        "Mask: %s | Speech: %s | Recruits: %d | Companions: %d | Hideouts found: %d/%d%s",
        if world.masked then "ON" else "off",
        if c.speech_enabled == false then "off" else "on",
        #(world.recruits or {}),
        c.companions or 0,
        hideouts_found,
        hideouts_total,
        if c.prompt_text ~= nil and c.prompt_text ~= "" then " | Prompt: " .. tostring(c.prompt_text) else ""
    )
    if world.active_encounter ~= nil then
        local act = world.active_encounter
        local squad = (act.ally_ids or {})
        local phase_text = if act.phase == "standoff"
            then string.format("standoff, nerve %d %s, %s", act.nerve or 0, World.nerve_state(act.nerve or 0), tostring(act.demand_text or "demand"))
            else tostring(act.state or "approaching")
        lines[#lines + 1] = string.format("ACTIVE ENCOUNTER: %s (%s, squad %d%s%s)", act.record_name or act.record_id, phase_text, 1 + #squad, if act.variant ~= nil and act.variant ~= "" then ", " .. tostring(act.variant) else "", if act.fists_only == true then ", fists only" else "")
    else
        lines[#lines + 1] = "No active encounter"
    end
    if type(c.settings_lines) == "table" then
        for _, line in ipairs(c.settings_lines) do
            lines[#lines + 1] = line
        end
    end
    if c.tracked_name ~= nil then
        lines[#lines + 1] = "Nearest ped tracked: " .. tostring(c.tracked_name)
    end
    if c.people ~= nil then
        lines[#lines + 1] = string.format("People known: %d | Strangers nearby: %d | Signals: %d", c.people or 0, c.strangers or 0, c.signals or 0)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Top nemeses:"
    local top = Presenter.top_records(world, 8, false)
    for _, r in ipairs(top) do
        local f = Data.faction(r.faction_id)
        lines[#lines + 1] = string.format("  %s  %s  %s/%s  hate %d %s", r.name, r.temper, Data.rank_name(r.rank), f.name, r.hate, Data.tier_name(Data.tier_for_hate(r.hate)))
    end
    if #world.recruits > 0 then
        lines[#lines + 1] = string.format("Recruits: %d", #world.recruits)
    end
    if #world.chronicle > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Latest:"
        local recent = Presenter.chronicle_lines(world, 4)
        for _, s in ipairs(recent) do
            lines[#lines + 1] = "  " .. s
        end
    end
    return lines
end

function Presenter.faction_lines(world: any): { string }
    local lines: { string } = {}
    for _, fid in ipairs(world.faction_order) do
        local f = world.factions[fid]
        local leader = World.faction_leader(world, fid)
        local wars: { string } = {}
        for _, oid in ipairs(world.faction_order) do
            if oid ~= fid and World.faction_at_war(world, fid, oid) then
                wars[#wars + 1] = Data.faction(oid).name
            end
        end
        lines[#lines + 1] = string.format(
            "%s | agenda %s | turf %d | leader %s | product %d | $%d%s",
            f.name,
            f.agenda or "expand",
            World.faction_territory(world, fid),
            if leader ~= nil then leader.name else "(vacant)",
            f.product,
            f.cash,
            if #wars > 0 then " | at war with " .. table.concat(wars, ", ") else ""
        )
    end
    return lines
end

return Presenter
