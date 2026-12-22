--!strict
-- Fast compact line-oriented codec for enRAGE VI world state.
-- Chosen over JSON for in-game load/save so encode/decode stay well inside the
-- Luau per-tick step budget. Pure Luau, deterministic output.

local Data = require("evi_data")

local Codec = {}
-- EVIW2 is the GTA-native world format: gang hideouts (product/cash/guards),
-- street memorials, crew agendas and encounter squads. EVIW1 saves are still
-- decoded for compatibility and re-encoded as EVIW2.
Codec.MAGIC = "EVIW2"
Codec.LEGACY_MAGIC = "EVIW1"
Codec.STAT_KEYS = {
    "records_created",
    "deeds_applied",
    "deaths",
    "promotions",
    "encounters_started",
    "encounters_resolved",
    "kindesses",
    "loot_cash",
    "loot_product",
    "standoffs",
    "talked_downs",
    "surrenders",
}

local function escape(value: any): string
    local s = tostring(value)
    if string.find(s, "[\\|\n\r\31]", 1) == nil and string.find(s, "|", 1, true) == nil then
        return s
    end
    s = string.gsub(s, "\\", "\\\\")
    s = string.gsub(s, "|", "\\p")
    s = string.gsub(s, "\n", "\\n")
    s = string.gsub(s, "\r", "\\r")
    s = string.gsub(s, "\31", "\\a")
    return s
end

local function unescape(s: string): string
    if string.find(s, "\\", 1, true) == nil then
        return s
    end
    return (string.gsub(s, "\\(.)", function(ch: string): string
        if ch == "p" then
            return "|"
        elseif ch == "n" then
            return "\n"
        elseif ch == "r" then
            return "\r"
        elseif ch == "a" then
            return "\31"
        elseif ch == "\\" then
            return "\\"
        end
        return ch
    end))
end

local function split(s: string, sep: string): { string }
    local out: { string } = {}
    local start = 1
    while true do
        local i = string.find(s, sep, start, true)
        if i == nil then
            out[#out + 1] = string.sub(s, start)
            break
        end
        out[#out + 1] = string.sub(s, start, i - 1)
        start = i + #sep
    end
    return out
end

local function join(list: { string }, sep: string): string
    return table.concat(list, sep)
end

local function num(v: string?): number
    return tonumber(v or "") or 0
end

local function bool_num(v: boolean?): string
    return if v == true then "1" else "0"
end

local function lines_join(lines: { string }): string
    return table.concat(lines, "\n")
end

-- ---------------------------------------------------------------------------
-- Encode
-- ---------------------------------------------------------------------------

function Codec.encode(world: any): string
    local lines: { string } = { Codec.MAGIC }
    local function add(...: any)
        local parts: { string } = {}
        for i = 1, select("#", ...) do
            parts[i] = escape(select(i, ...))
        end
        lines[#lines + 1] = table.concat(parts, "|")
    end

    add("META", world.schema_version or Data.SCHEMA_VERSION, world.rng_state or 1, world.day or 1, world.next_id or 1, bool_num(world.masked), world.people_next_id or 1)
    for _, key in ipairs(Codec.STAT_KEYS) do
        add("STAT", key, (world.stats or {})[key] or 0)
    end

    local faction_order = world.faction_order or {}
    for _, fid in ipairs(faction_order) do
        local f = world.factions[fid]
        local r = f.roster or {}
        local r1 = join(r[1] or {}, ",")
        local r2 = join(r[2] or {}, ",")
        local r3 = join(r[3] or {}, ",")
        local r4 = join(r[4] or {}, ",")
        add("FAC", f.id, f.name or "", f.home or "", f.product or 0, f.cash or 0, r1, r2, r3, r4, f.agenda or "expand")
    end
    for i = 1, #faction_order do
        local a = faction_order[i]
        local fa = world.factions[a]
        for j = i + 1, #faction_order do
            local b = faction_order[j]
            local rel = (fa.relations or {})[b] or 0
            if rel ~= 0 then
                add("FR", a, b, rel)
            end
        end
    end

    for _, hideout_id in ipairs(world.hideout_order or {}) do
        local c = (world.hideouts or {})[hideout_id]
        if c ~= nil then
            add("HIDEOUT", c.id or hideout_id, c.name or "", c.faction_id or "", c.district_id or "", c.product or 0, c.cash or 0, c.guards or 0, bool_num(c.discovered), c.last_hit_day or 0)
        end
    end
    for _, f in ipairs(world.memorials or {}) do
        add("MEMORIAL", f.id or "", f.record_id or "", f.record_name or "", f.district_id or "", f.faction_id or "", f.day or 0, bool_num(f.done))
    end

    for _, id in ipairs(world.record_order or {}) do
        local r = world.records[id]
        if r ~= nil then
            local traits = r.traits or {}
            local backstory = r.backstory or {}
            local scars = r.scars or {}
            local deeds = r.deeds or {}
            local rels = r.relations or {}
            add(
                "REC",
                r.id,
                r.name or "",
                r.temper or "Drifter",
                traits[1] or "",
                traits[2] or "",
                r.quirk or "",
                r.trade or "",
                r.faith or "",
                r.family or "",
                backstory[1] or "",
                backstory[2] or "",
                r.faction_id or "",
                r.rank or 4,
                r.hate or 0,
                r.status or "alive",
                join(scars, "\31"),
                r.district_id or "",
                r.source or "faction",
                r.model or "",
                r.first_day or 1,
                r.last_day or 1,
                r.last_deed_day or 0,
                r.truce_until_day or 0,
                bool_num(r.paid_off),
                r.recruited_day or 0,
                r.death_day or 0,
                r.death_cause or "",
                r.promoted_day or 0,
                bool_num(r.interrogated),
                r.need or "money",
                r.stress or 0,
                r.goal or "climb the ranks"
            )
            for _, d in ipairs(deeds) do
                add("DEED", r.id, d.kind or "", d.day or 0, d.delta or 0, d.note or "")
            end
            for _, rel in ipairs(rels) do
                add("REL", r.id, rel.id or "", rel.kind or "friend", rel.strength or 0)
            end
            for _, w in ipairs(r.wounds or {}) do
                add("WOUND", r.id, w.part or "", w.severity or "", w.kind or "", w.day or 0, w.cause or "")
            end
        end
    end

    -- Lightweight people registry (strangers the player has dealt with).
    for _, pid in ipairs(world.people_order or {}) do
        local p = (world.people or {})[pid]
        if p ~= nil then
            local pt = p.traits or {}
            add(
                "PERSON",
                p.id or pid,
                p.name or "",
                p.temper or "Drifter",
                pt[1] or "",
                pt[2] or "",
                p.quirk or "",
                p.trade or "",
                p.faith or "",
                p.district_id or "",
                p.model or "",
                p.last_day or 1,
                p.met or 0,
                p.greet or 0,
                p.antagonize or 0,
                p.standing or Data.PERSON_STANDING_NEUTRAL,
                p.linked_record_id or "",
                p.need or "money",
                p.stress or 20,
                p.goal or "get by"
            )
        end
    end

    for _, c in ipairs(world.chronicle or {}) do
        add("CHR", c.day or 0, c.kind or "", c.record_id or "", c.text or "")
    end
    for _, n in ipairs(world.news_queue or {}) do
        add("NEWS", n.district_id or "", n.day or 0, n.headline or "", n.text or "")
    end
    local newspapers = world.newspapers or {}
    for _, dist_def in ipairs(Data.DISTRICTS) do
        local dist = newspapers[dist_def.id]
        if type(dist) == "table" then
            for _, a in ipairs(dist.articles or {}) do
                add("ART", dist.district_id or dist_def.id, dist.name or dist_def.paper, dist.day or 0, a.day or 0, a.headline or "", a.text or "")
            end
        end
    end
    -- Cooldowns map: deterministic key order.
    local cd_keys: { string } = {}
    for id, _ in pairs(world.cooldowns or {}) do
        cd_keys[#cd_keys + 1] = id
    end
    table.sort(cd_keys)
    for _, id in ipairs(cd_keys) do
        add("CD", id, world.cooldowns[id])
    end
    for _, id in ipairs(world.recruits or {}) do
        add("RECRUIT", id)
    end
    local active = world.active_encounter
    if active ~= nil then
        add(
            "ACTIVE",
            active.record_id or "",
            active.started_day or 0,
            active.state or "",
            active.record_name or "",
            active.district_id or "",
            join(active.ally_ids or {}, ","),
            active.phase or "approach",
            bool_num(active.fists_only),
            active.variant or "",
            active.demand_kind or "",
            active.demand_text or "",
            active.nerve or 50,
            active.player_backup or 0
        )
    end
    return lines_join(lines)
end

-- ---------------------------------------------------------------------------
-- Decode
-- ---------------------------------------------------------------------------

function Codec.decode(text: string): (any?, string?)
    if type(text) ~= "string" then
        return nil, "not a string"
    end
    local first_nl = string.find(text, "\n", 1, true)
    local first_line = if first_nl ~= nil then string.sub(text, 1, first_nl - 1) else text
    local legacy = first_line == Codec.LEGACY_MAGIC
    if first_line ~= Codec.MAGIC and not legacy then
        return nil, "bad magic"
    end
    local world: any = {
        schema_version = Data.SCHEMA_VERSION,
        rng_state = 1,
        day = 1,
        next_id = 1,
        record_order = {},
        records = {},
        faction_order = {},
        factions = {},
        newspapers = {},
        chronicle = {},
        news_queue = {},
        active_encounter = nil,
        cooldowns = {},
        recruits = {},
        masked = false,
        hideouts = {},
        hideout_order = {},
        memorials = {},
        people = {},
        people_order = {},
        people_next_id = 1,
        stats = {},
    }
    for _, key in ipairs(Codec.STAT_KEYS) do
        world.stats[key] = 0
    end

    for line in string.gmatch(text, "[^\n]+") do
        if line ~= Codec.MAGIC and line ~= Codec.LEGACY_MAGIC then
            local p = split(line, "|")
            local tag = p[1]
            if tag == "META" then
                world.schema_version = num(p[2])
                world.rng_state = num(p[3])
                world.day = num(p[4])
                world.next_id = num(p[5])
                world.masked = p[6] == "1"
                world.people_next_id = num(p[7])
                local ver = world.schema_version
                if ver ~= Data.SCHEMA_VERSION then
                    -- EVIW1 (schema 1) and EVIW2 alpha.4 saves (schema 2) are
                    -- older formats of the same line codec: accept and upgrade.
                    if ver < 1 or ver > Data.SCHEMA_VERSION then
                        return nil, "unsupported schema_version " .. tostring(world.schema_version)
                    end
                    world.schema_version = Data.SCHEMA_VERSION
                end
            elseif tag == "PERSON" then
                local pid = unescape(p[2] or "")
                local district_id = unescape(p[10] or "")
                if pid ~= "" then
                    local last_day = num(p[12])
                    local person: any = {
                        id = pid,
                        name = unescape(p[3] or "Stranger"),
                        temper = unescape(p[4] or "Drifter"),
                        traits = { unescape(p[5] or ""), unescape(p[6] or "") },
                        quirk = unescape(p[7] or ""),
                        trade = unescape(p[8] or "worker"),
                        faith = unescape(p[9] or "none"),
                        district_id = district_id,
                        faction_id = Data.district_faction(district_id),
                        rank = 4,
                        model = unescape(p[11] or ""),
                        first_day = last_day,
                        last_day = last_day,
                        met = num(p[13]),
                        greet = num(p[14]),
                        antagonize = num(p[15]),
                        standing = num(p[16]),
                        linked_record_id = if unescape(p[17] or "") ~= "" then unescape(p[17] or "") else nil,
                        need = unescape(p[18] or "money"),
                        stress = num(p[19]),
                        goal = unescape(p[20] or "get by"),
                        known = false,
                    }
                    world.people[pid] = person
                    world.people_order[#world.people_order + 1] = pid
                end
            elseif tag == "STAT" then
                world.stats[p[2]] = num(p[3])
            elseif tag == "HIDEOUT" or tag == "CAMP" then
                -- CAMP is the legacy EVIW1 hideout tag.
                local hideout: any = {
                    id = unescape(p[2] or ""),
                    name = unescape(p[3] or ""),
                    faction_id = unescape(p[4] or ""),
                    district_id = unescape(p[5] or ""),
                    product = num(p[6]),
                    cash = num(p[7]),
                    guards = num(p[8]),
                    discovered = p[9] == "1",
                    last_hit_day = num(p[10]),
                }
                world.hideouts[hideout.id] = hideout
                world.hideout_order[#world.hideout_order + 1] = hideout.id
            elseif tag == "MEMORIAL" or tag == "FUNERAL" then
                -- FUNERAL is the legacy EVIW1 street-memorial tag.
                world.memorials[#world.memorials + 1] = {
                    id = unescape(p[2] or ""),
                    record_id = unescape(p[3] or ""),
                    record_name = unescape(p[4] or ""),
                    district_id = unescape(p[5] or ""),
                    faction_id = unescape(p[6] or ""),
                    day = num(p[7]),
                    done = p[8] == "1",
                }
            elseif tag == "FAC" then
                local faction: any = {
                    id = unescape(p[2] or ""),
                    name = unescape(p[3] or ""),
                    home = unescape(p[4] or ""),
                    product = num(p[5]),
                    cash = num(p[6]),
                    roster = { [1] = {}, [2] = {}, [3] = {}, [4] = {} },
                    relations = {},
                    agenda = unescape(p[11] or "expand"),
                }
                for rank = 1, 4 do
                    local field = p[6 + rank] or ""
                    if field ~= "" then
                        local ids = split(field, ",")
                        for k = 1, #ids do
                            faction.roster[rank][k] = ids[k]
                        end
                    end
                end
                world.factions[faction.id] = faction
                world.faction_order[#world.faction_order + 1] = faction.id
            elseif tag == "FR" then
                local a = world.factions[p[2]]
                local b = world.factions[p[3]]
                local rel = num(p[4])
                if a ~= nil and b ~= nil then
                    a.relations[p[3]] = rel
                    b.relations[p[2]] = rel
                end
            elseif tag == "REC" then
                local rec: any = {
                    id = unescape(p[2] or ""),
                    name = unescape(p[3] or ""),
                    temper = unescape(p[4] or "Drifter"),
                    traits = { unescape(p[5] or ""), unescape(p[6] or "") },
                    quirk = unescape(p[7] or ""),
                    trade = unescape(p[8] or ""),
                    faith = unescape(p[9] or ""),
                    family = unescape(p[10] or ""),
                    backstory = { unescape(p[11] or ""), unescape(p[12] or "") },
                    faction_id = unescape(p[13] or ""),
                    rank = num(p[14]),
                    hate = num(p[15]),
                    status = unescape(p[16] or "alive"),
                    scars = {},
                    district_id = unescape(p[18] or ""),
                    source = unescape(p[19] or "faction"),
                    model = unescape(p[20] or ""),
                    first_day = num(p[21]),
                    last_day = num(p[22]),
                    last_deed_day = num(p[23]),
                    truce_until_day = num(p[24]),
                    paid_off = p[25] == "1",
                    recruited_day = num(p[26]),
                    death_day = num(p[27]),
                    death_cause = unescape(p[28] or ""),
                    promoted_day = num(p[29]),
                    interrogated = p[30] == "1",
                    need = unescape(p[31] or "money"),
                    stress = num(p[32]),
                    goal = unescape(p[33] or "climb the ranks"),
                    deeds = {},
                    relations = {},
                    wounds = {},
                }
                if (p[17] or "") ~= "" then
                    rec.scars = split(unescape(p[17]), "\31")
                end
                world.records[rec.id] = rec
                world.record_order[#world.record_order + 1] = rec.id
            elseif tag == "DEED" then
                local rec = world.records[p[2]]
                if rec ~= nil then
                    local note = unescape(p[6] or "")
                    local d: any = { kind = unescape(p[3] or ""), day = num(p[4]), delta = num(p[5]) }
                    if note ~= "" then
                        d.note = note
                    end
                    rec.deeds[#rec.deeds + 1] = d
                end
            elseif tag == "REL" then
                local rec = world.records[p[2]]
                if rec ~= nil then
                    rec.relations[#rec.relations + 1] = {
                        id = unescape(p[3] or ""),
                        kind = unescape(p[4] or "friend"),
                        strength = num(p[5]),
                    }
                end
            elseif tag == "WOUND" then
                local rec = world.records[p[2]]
                if rec ~= nil then
                    rec.wounds[#rec.wounds + 1] = {
                        part = unescape(p[3] or ""),
                        severity = unescape(p[4] or ""),
                        kind = unescape(p[5] or ""),
                        day = num(p[6]),
                        cause = unescape(p[7] or ""),
                    }
                end
            elseif tag == "CHR" then
                world.chronicle[#world.chronicle + 1] = {
                    day = num(p[2]),
                    kind = unescape(p[3] or ""),
                    record_id = unescape(p[4] or ""),
                    text = unescape(p[5] or ""),
                }
            elseif tag == "NEWS" then
                world.news_queue[#world.news_queue + 1] = {
                    district_id = unescape(p[2] or ""),
                    day = num(p[3]),
                    headline = unescape(p[4] or ""),
                    text = unescape(p[5] or ""),
                }
            elseif tag == "ART" then
                local did = unescape(p[2] or "")
                local paper = world.newspapers[did]
                if paper == nil then
                    paper = {
                        district_id = did,
                        name = unescape(p[3] or ""),
                        day = num(p[4]),
                        articles = {},
                    }
                    world.newspapers[did] = paper
                end
                paper.articles[#paper.articles + 1] = {
                    headline = unescape(p[6] or ""),
                    text = unescape(p[7] or ""),
                    day = num(p[5]),
                }
            elseif tag == "CD" then
                world.cooldowns[unescape(p[2] or "")] = num(p[3])
            elseif tag == "RECRUIT" then
                world.recruits[#world.recruits + 1] = unescape(p[2] or "")
            elseif tag == "ACTIVE" then
                local rid = unescape(p[2] or "")
                if rid ~= "" then
                    local ally_ids: { string } = {}
                    local ally_field = p[7] or ""
                    if ally_field ~= "" then
                        local ids = split(ally_field, ",")
                        for k = 1, #ids do
                            ally_ids[k] = ids[k]
                        end
                    end
                    world.active_encounter = {
                        record_id = rid,
                        started_day = num(p[3]),
                        state = unescape(p[4] or ""),
                        record_name = unescape(p[5] or ""),
                        district_id = unescape(p[6] or ""),
                        ally_ids = ally_ids,
                        phase = unescape(p[8] or "approach"),
                        fists_only = p[9] == "1",
                        variant = unescape(p[10] or ""),
                        demand_kind = unescape(p[11] or ""),
                        demand_text = unescape(p[12] or ""),
                        nerve = num(p[13]),
                        player_backup = num(p[14]),
                    }
                end
            end
        end
    end
    -- Ensure faction relations tables have all keys (defaults to 0).
    for _, a_id in ipairs(world.faction_order) do
        local fa = world.factions[a_id]
        for _, b_id in ipairs(world.faction_order) do
            if a_id ~= b_id and fa.relations[b_id] == nil then
                fa.relations[b_id] = 0
            end
        end
    end
    if legacy then
        world.schema_version = Data.SCHEMA_VERSION
    elseif world.schema_version ~= Data.SCHEMA_VERSION then
        -- Covers files without a META line or with an out-of-range version.
        return nil, "unsupported schema_version " .. tostring(world.schema_version)
    end
    if world.people_next_id < 1 then
        world.people_next_id = 1
    end
    return world, nil
end

return Codec
