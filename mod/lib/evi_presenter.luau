--!strict
-- Pure presentation helpers for enRAGE VI: name cards, toasts, newspapers,
-- chronicle and debug text. No game calls.

local Data = require("evi_data")
local World = require("evi_world")

local Presenter = {}

function Presenter.record_title(record: any, world: any?): string
    local faction = Data.faction(record.faction_id)
    return string.format("%s - %s %s of the %s", record.name, record.temper, Data.rank_name(record.rank), faction.name)
end

function Presenter.record_lines(record: any, world: any?): { string }
    local faction = Data.faction(record.faction_id)
    local district = Data.district(record.district_id)
    local tier = Data.tier_name(Data.tier_for_hate(record.hate))
    local mood = Data.temper(record.temper)
    local lines: { string } = {}
    lines[1] = string.format("%s %s of the %s", record.temper, Data.rank_name(record.rank), faction.name)
    lines[2] = string.format("%s | %s | %s", record.traits[1] or "?", record.traits[2] or "?", record.quirk or "?")
    lines[3] = string.format("%s | %s | hate %d (%s)", district.name, record.trade or "worker", record.hate, tier)
    lines[4] = mood.description
    if #record.scars > 0 then
        lines[#lines + 1] = "Scars: " .. table.concat(record.scars, ", ")
    end
    if record.status ~= "alive" then
        lines[#lines + 1] = "Status: " .. record.status
    end
    return lines
end

function Presenter.name_card(record: any, world: any): any
    return {
        id = record.id,
        title = record.name,
        subtitle = string.format("%s %s of the %s", record.temper, Data.rank_name(record.rank), Data.faction(record.faction_id).name),
        lines = Presenter.record_lines(record, world),
    }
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
        end
        return string.format("%s slipped away.", ev.record_name or "Your nemesis")
    elseif t == "war_skirmish" then
        return string.format("Gang war: %s was killed.", ev.record_name or "A soldier")
    elseif t == "recruit" then
        return string.format("%s rides with you now.", ev.record_name or "A new recruit")
    elseif t == "telegraph" then
        return string.format("Telegram sent to %s (%s).", ev.record_name or "nemesis", tostring(ev.action))
    elseif t == "interrogation" then
        return string.format("%s: %s", ev.record_name or "Suspect", ev.text or "")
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
    if world.active_encounter ~= nil then
        lines[#lines + 1] = string.format("ACTIVE ENCOUNTER: %s (%s)", world.active_encounter.record_name or world.active_encounter.record_id, world.active_encounter.state or "")
    else
        lines[#lines + 1] = "No active encounter"
    end
    if c.tracked_name ~= nil then
        lines[#lines + 1] = "Nearest ped tracked: " .. tostring(c.tracked_name)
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
            "%s | leader %s | supplies %d | $%d%s",
            f.name,
            if leader ~= nil then leader.name else "(vacant)",
            f.supplies,
            f.treasury,
            if #wars > 0 then " | at war with " .. table.concat(wars, ", ") else ""
        )
    end
    return lines
end

return Presenter
