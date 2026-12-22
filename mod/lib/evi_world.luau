--!strict
-- enRAGE VI domain core: GTA VI-native world state, identities, grudges, crews,
-- gang hideouts and operations, street memorials, social propagation,
-- interrogation, burner messages, recruits, encounters and daily simulation.
-- Pure Luau: no VISE or game calls, fully unit-testable offline.

local Data = require("evi_data")
local Rng = require("evi_rng")
local Codec = require("evi_codec")

local World = {}

local function clamp(v: number, lo: number, hi: number): number
    if v < lo then
        return lo
    elseif v > hi then
        return hi
    end
    return v
end

local function round2(v: number): number
    return math.floor(v * 100 + 0.5) / 100
end

local function copy_list<T>(src: { T }): { T }
    local out: { T } = {}
    for i = 1, #src do
        out[i] = src[i]
    end
    return out
end

-- ---------------------------------------------------------------------------
-- Lookups and small helpers
-- ---------------------------------------------------------------------------

function World.alive_count(world: any): number
    local n = 0
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and r.status == "alive" then
            n += 1
        end
    end
    return n
end

function World.nemesis_count(world: any): number
    local n = 0
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and r.hate >= Data.TIER_RESENTFUL then
            n += 1
        end
    end
    return n
end

function World.faction_leader(world: any, faction_id: string): any?
    local f = world.factions[faction_id]
    if f == nil then
        return nil
    end
    local ids = f.roster[1]
    if ids == nil or #ids == 0 then
        return nil
    end
    return world.records[ids[1]]
end

function World.faction_member_ids(world: any, faction_id: string): { string }
    local out: { string } = {}
    local f = world.factions[faction_id]
    if f == nil then
        return out
    end
    for rank = 1, 4 do
        local ids = f.roster[rank] or {}
        for _, id in ipairs(ids) do
            out[#out + 1] = id
        end
    end
    return out
end

function World.faction_at_war(world: any, a_id: string, b_id: string): boolean
    local a = world.factions[a_id]
    if a == nil then
        return false
    end
    local rel = a.relations[b_id]
    return rel ~= nil and rel <= -60
end

function World.set_faction_relation(world: any, a_id: string, b_id: string, value: number)
    if a_id == b_id or world.factions[a_id] == nil or world.factions[b_id] == nil then
        return
    end
    local v = clamp(math.floor(value + 0.5), -100, 100)
    world.factions[a_id].relations[b_id] = v
    world.factions[b_id].relations[a_id] = v
end

function World.add_chronicle(world: any, kind: string, text: string, day: number?, record_id: string?)
    local d = day or world.day
    local entry = { day = d, kind = kind, text = text, record_id = record_id or "" }
    local c = world.chronicle
    c[#c + 1] = entry
    while #c > Data.MAX_CHRONICLE do
        table.remove(c, 1)
    end
    return entry
end

function World.add_news(world: any, district_id: string, headline: string, text: string, day: number?)
    local q = world.news_queue
    q[#q + 1] = {
        district_id = district_id,
        headline = headline,
        text = text,
        day = day or world.day,
    }
    while #q > Data.MAX_NEWS_QUEUE do
        table.remove(q, 1)
    end
end

function World.add_relation(world: any, a_id: string, b_id: string, kind: string, strength: number)
    if a_id == b_id then
        return
    end
    local a = world.records[a_id]
    local b = world.records[b_id]
    if a == nil or b == nil then
        return
    end
    local s = round2(clamp(strength, 0.0, 1.0))
    local function upsert(rec: any, other_id: string)
        for _, rel in ipairs(rec.relations) do
            if rel.id == other_id then
                rel.kind = kind
                rel.strength = s
                return
            end
        end
        rec.relations[#rec.relations + 1] = { id = other_id, kind = kind, strength = s }
    end
    upsert(a, b_id)
    upsert(b, a_id)
end

-- ---------------------------------------------------------------------------
-- Identity generation
-- ---------------------------------------------------------------------------

local function random_name(world: any, rng: any, force_new: boolean?): string
    for _ = 1, 12 do
        local first = Rng.pick(rng, Data.FIRST_NAMES) or "Marcus"
        local last = Rng.pick(rng, Data.LAST_NAMES) or "Vale"
        local name = first .. " " .. last
        local taken = false
        if world.records ~= nil then
            for _, r in pairs(world.records) do
                if r.name == name and r.status ~= "dead" then
                    taken = true
                    break
                end
            end
        end
        if not taken or not force_new then
            return name
        end
    end
    return "Marcus Vale"
end

local function pick_two_traits(rng: any): { string }
    local n = #Data.TRAITS
    local i = Rng.int(rng, 1, n)
    local j = Rng.int(rng, 1, n - 1)
    if j >= i then
        j += 1
    end
    local a = Data.TRAITS[i]
    local b = Data.TRAITS[j]
    return { a.label, b.label }
end

local function make_backstory(rng: any, district_id: string): { string }
    local district = Data.district(district_id)
    local n = #Data.LIFE_EVENTS
    local i = Rng.int(rng, 1, n)
    local j = Rng.int(rng, 1, n - 1)
    if j >= i then
        j += 1
    end
    local a = Data.LIFE_EVENTS[i]
    local b = Data.LIFE_EVENTS[j]
    local items = { a, b }
    if a[1] < b[1] then
        items = { b, a }
    end
    local out: { string } = {}
    for k, ev in ipairs(items) do
        local year = 2026 - ev[1]
        local text = string.gsub(ev[2], "%%s", district.name)
        out[k] = string.format("%d - %s", year, text)
    end
    return out
end

local function new_record(world: any, rng: any, opts: any?): any
    local o = opts or {}
    local faction_id = o.faction_id
    if faction_id == nil and o.faction_index ~= nil then
        local f = Data.FACTIONS[o.faction_index] or Data.FACTIONS[1]
        faction_id = f.id
    end
    local faction = Data.faction(faction_id or Rng.pick(rng, Data.FACTIONS).id)
    local home = faction.home
    local district_id = o.district_id or home
    local rank = o.rank or 4
    local temper = o.temper or Rng.pick(rng, Data.TEMPER_ORDER) or "Drifter"
    local trait_labels
    if o.traits ~= nil and #o.traits >= 2 then
        trait_labels = { o.traits[1], o.traits[2] }
    else
        trait_labels = pick_two_traits(rng)
    end
    local name = o.name or random_name(world, rng, true)
    local family_district = Data.district(Rng.pick(rng, Data.DISTRICTS).id)
    local family_template = Rng.pick(rng, Data.FAMILY_TEMPLATES) or "has family in %s"
    local id = string.format("n%04d", world.next_id)
    world.next_id += 1
    local rec = {
        id = id,
        name = name,
        temper = temper,
        traits = trait_labels,
        quirk = o.quirk or Rng.pick(rng, Data.QUIRKS) or "keeps to himself",
        trade = o.trade or Rng.pick(rng, Data.TRADES) or "dock worker",
        faith = o.faith or Rng.pick(rng, Data.FAITHS) or "none",
        family = o.family or string.format(string.gsub(family_template, "%%s", family_district.name)),
        backstory = o.backstory or make_backstory(rng, district_id),
        need = o.need or Rng.pick(rng, Data.NEEDS) or "money",
        stress = o.stress or Rng.int(rng, 10, 40),
        goal = o.goal or Rng.pick(rng, Data.GOALS) or "climb the ranks",
        faction_id = faction.id,
        rank = rank,
        hate = o.hate or 0,
        status = "alive",
        scars = {},
        district_id = district_id,
        source = o.source or "faction",
        model = o.model or Data.MODEL_DEFAULT,
        first_day = o.first_day or world.day,
        last_day = world.day,
        last_deed_day = 0,
        deeds = {},
        relations = {},
        wounds = {},
        truce_until_day = 0,
        paid_off = false,
        recruited_day = 0,
        death_day = 0,
        death_cause = "",
        promoted_day = 0,
        interrogated = false,
    }
    world.records[id] = rec
    world.record_order[#world.record_order + 1] = id
    world.stats.records_created += 1
    return rec
end

local function add_to_roster(world: any, rec: any)
    local f = world.factions[rec.faction_id]
    if f == nil then
        return
    end
    local rank = rec.rank or 4
    local list = f.roster[rank]
    if list == nil then
        list = {}
        f.roster[rank] = list
    end
    list[#list + 1] = rec.id
end

local function remove_from_roster(world: any, faction_id: string, id: string): number?
    local f = world.factions[faction_id]
    if f == nil then
        return nil
    end
    for rank = 1, 4 do
        local list = f.roster[rank]
        if list ~= nil then
            for i = #list, 1, -1 do
                if list[i] == id then
                    table.remove(list, i)
                    return rank
                end
            end
        end
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- World creation and ambient adoption
-- ---------------------------------------------------------------------------

function World.new(opts: any?): any
    local o = opts or {}
    local day = o.day or 1
    local world: any = {
        schema_version = Data.SCHEMA_VERSION,
        rng_state = o.seed or Data.WORLD_SEED,
        day = day,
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
        stats = {
            records_created = 0,
            deeds_applied = 0,
            deaths = 0,
            promotions = 0,
            encounters_started = 0,
            encounters_resolved = 0,
            kindesses = 0,
            loot_cash = 0,
            loot_product = 0,
            standoffs = 0,
            talked_downs = 0,
            surrenders = 0,
        },
    }
    for _, fdef in ipairs(Data.FACTIONS) do
        local rels: { [string]: number } = {}
        for _, other in ipairs(Data.FACTIONS) do
            rels[other.id] = 0
        end
        world.factions[fdef.id] = {
            id = fdef.id,
            name = fdef.name,
            home = fdef.home,
            roster = { [1] = {}, [2] = {}, [3] = {}, [4] = {} },
            product = 20,
            cash = 100,
            relations = rels,
            agenda = Data.AGENDAS[#world.faction_order % #Data.AGENDAS + 1],
        }
        world.faction_order[#world.faction_order + 1] = fdef.id
    end
    for _, pair in ipairs(Data.INITIAL_FACTION_RELATIONS) do
        World.set_faction_relation(world, pair[1], pair[2], pair[3])
    end
    for i = 1, #world.faction_order do
        for j = i + 1, #world.faction_order do
            local a = world.faction_order[i]
            local b = world.faction_order[j]
            if World.faction_at_war(world, a, b) then
                local text = string.format("The %s and the %s are at war.", Data.faction(a).name, Data.faction(b).name)
                World.add_chronicle(world, "war", text, day)
                World.add_news(world, Data.faction(a).home, string.format("%s at war with %s", Data.faction(a).name, Data.faction(b).name), text, day)
            end
        end
    end

    local rng = Rng.new(world.rng_state)
    for _, f in ipairs(Data.FACTIONS) do
        local faction = world.factions[f.id]
        faction.product = Rng.int(rng, 20, 45)
        faction.cash = Rng.int(rng, 120, 320)
        for rank = 1, 4 do
            local target = Data.RANK_TARGETS[rank]
            while #faction.roster[rank] < target do
                local rec = new_record(world, rng, {
                    faction_id = f.id,
                    district_id = f.home,
                    rank = rank,
                    source = "faction",
                })
                add_to_roster(world, rec)
            end
        end
    end
    -- Seed a couple of ties inside each faction so deaths have consequences.
    for _, f in ipairs(Data.FACTIONS) do
        local faction = world.factions[f.id]
        local captain = faction.roster[3][1]
        local soldier = faction.roster[4][1]
        local underboss = faction.roster[2][1]
        if captain ~= nil and soldier ~= nil then
            World.add_relation(world, captain, soldier, "kin", round2(0.55 + Rng.float(rng) * 0.4))
        end
        if underboss ~= nil and captain ~= nil then
            World.add_relation(world, underboss, captain, "friend", round2(0.5 + Rng.float(rng) * 0.35))
        end
    end
    -- One crew hideout per faction, located in its home district (turf anchor).
    for _, f in ipairs(Data.FACTIONS) do
        local hideout_id = "hideout_" .. f.id
        world.hideouts[hideout_id] = {
            id = hideout_id,
            name = Data.hideout_name(f.home, f.name),
            faction_id = f.id,
            district_id = f.home,
            product = Rng.int(rng, 25, 45),
            cash = Rng.int(rng, 100, 250),
            guards = Rng.int(rng, 2, 4),
            discovered = false,
            last_hit_day = 0,
        }
        world.hideout_order[#world.hideout_order + 1] = hideout_id
    end
    world.rng_state = rng.state
    World.publish_newspapers(world, day, rng)
    world.rng_state = rng.state
    return world
end

local function prune_ambient(world: any, protect_id: string?): boolean
    local protected: { [string]: boolean } = {}
    if protect_id ~= nil then
        protected[protect_id] = true
    end
    local active = world.active_encounter
    if active ~= nil then
        if active.record_id ~= nil then
            protected[active.record_id] = true
        end
        -- Squad allies stay alive for the whole encounter, even if they are
        -- ambient records and would otherwise be the cheapest one to prune.
        for _, ally_id in ipairs(active.ally_ids or {}) do
            protected[ally_id] = true
        end
    end
    local victim_id: string? = nil
    local victim_score = math.huge
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and r.source == "ambient" and not protected[id] and r.status ~= "recruited" then
            local score = r.hate + (if r.status == "dead" then -1000 else 0)
            if score < victim_score then
                victim_score = score
                victim_id = id
            end
        end
    end
    if victim_id == nil then
        return false
    end
    local rec = world.records[victim_id]
    remove_from_roster(world, rec.faction_id, victim_id)
    for _, other in pairs(world.records) do
        local rels = other.relations
        for i = #rels, 1, -1 do
            if rels[i].id == victim_id then
                table.remove(rels, i)
            end
        end
    end
    world.records[victim_id] = nil
    for i = #world.record_order, 1, -1 do
        if world.record_order[i] == victim_id then
            table.remove(world.record_order, i)
        end
    end
    world.cooldowns[victim_id] = nil
    return true
end

function World.adopt_ambient(world: any, opts: any): any
    local o = opts or {}
    local ambient_count = 0
    for _, id in ipairs(world.record_order) do
        local r = world.records[id]
        if r ~= nil and r.source == "ambient" then
            ambient_count += 1
        end
    end
    if ambient_count >= Data.MAX_AMBIENT or #world.record_order >= Data.MAX_RECORDS then
        if not prune_ambient(world, nil) then
            -- No prunable ambient record (for example all ambient slots are
            -- recruited/active): refuse to grow past the cap.
            return nil
        end
    end
    local rng = Rng.new(world.rng_state)
    local district_id = o.district_id or Rng.pick(rng, Data.DISTRICTS).id
    local faction_id = o.faction_id or Data.district_faction(district_id)
    local rec = new_record(world, rng, {
        name = o.name,
        faction_id = faction_id,
        district_id = district_id,
        rank = 4,
        source = "ambient",
        model = o.model or Data.MODEL_DEFAULT,
        hate = o.hate or 0,
        temper = o.temper,
        traits = o.traits,
        trade = o.trade,
        faith = o.faith,
        quirk = o.quirk,
        family = o.family,
        backstory = o.backstory,
        need = o.need,
        stress = o.stress,
        goal = o.goal,
    })
    add_to_roster(world, rec)
    -- Give the new face one tie to an existing member so death and betrayal matter.
    local members = World.faction_member_ids(world, faction_id)
    local candidates: { string } = {}
    for _, id in ipairs(members) do
        if id ~= rec.id then
            local r = world.records[id]
            if r ~= nil and r.status == "alive" then
                candidates[#candidates + 1] = id
            end
        end
    end
    local other_id = Rng.pick(rng, candidates)
    if other_id ~= nil then
        local kind = if Rng.chance(rng, 0.5) then "kin" else "friend"
        World.add_relation(world, rec.id, other_id, kind, round2(0.45 + Rng.float(rng) * 0.5))
    end
    world.rng_state = rng.state
    if o.quiet ~= true then
        World.add_chronicle(world, "identity", string.format("A new face in %s: %s, a %s %s.", Data.district(district_id).name, rec.name, rec.temper, rec.trade), world.day, rec.id)
    end
    return rec
end

-- ---------------------------------------------------------------------------
-- Grudges, deeds and death propagation
-- ---------------------------------------------------------------------------

local function change_hate(record: any, delta: number, kind: string, day: number): number
    local old = record.hate
    local new = clamp(old + delta, 0, 100)
    record.hate = new
    record.last_deed_day = day
    record.last_day = day
    record.deeds[#record.deeds + 1] = { kind = kind, day = day, delta = new - old }
    while #record.deeds > Data.MAX_DEEDS do
        table.remove(record.deeds, 1)
    end
    return new
end

local function scale_amount(base: number, temper_id: string, scale: number): number
    local temper = Data.temper(temper_id)
    local mult = if base >= 0 then temper.negative_mult else temper.positive_mult
    local raw = base * mult * scale
    if raw >= 0 then
        return math.floor(raw + 0.5)
    end
    return -math.floor(-raw + 0.5)
end

-- ---------------------------------------------------------------------------
-- Wounds / X-ray, routines, disguise, hideouts
-- ---------------------------------------------------------------------------

local function id_hash(id: string): number
    local h = 17
    for i = 1, #id do
        h = (h * 31 + string.byte(id, i)) % 1000003
    end
    return h
end

function World.add_wound(world: any, record_id: string, cause: string?, day: number?): any?
    local rec = world.records[record_id]
    if rec == nil or rec.status ~= "alive" then
        return nil
    end
    local d = day or world.day
    local n = #rec.wounds + 1
    local seed = id_hash(rec.id) + n * 17 + d * 7
    local part = Data.WOUND_PARTS[(seed + rec.rank * 3) % #Data.WOUND_PARTS + 1]
    local kind = Data.WOUND_KINDS[(seed + n) % #Data.WOUND_KINDS + 1]
    local severity = if rec.hate >= Data.TIER_MURDEROUS
        then "critical"
        elseif rec.hate >= Data.TIER_VENGEFUL then "deep"
        else "graze"
    local wound = {
        part = part,
        kind = kind,
        severity = severity,
        day = d,
        cause = cause or "assault",
    }
    rec.wounds[#rec.wounds + 1] = wound
    while #rec.wounds > Data.MAX_WOUNDS do
        table.remove(rec.wounds, 1)
    end
    return wound
end

function World.wound_summary(record: any): string
    local wounds = record.wounds or {}
    if #wounds == 0 then
        return "no wounds on record"
    end
    local parts: { string } = {}
    local start = math.max(1, #wounds - 2)
    for i = start, #wounds do
        local w = wounds[i]
        parts[#parts + 1] = string.format("%s %s (%s)", w.severity, w.kind, w.part)
    end
    return table.concat(parts, "; ")
end

-- Deterministic daily routine: where a record can be found at a given hour.
function World.routine_for(record: any, hour: number?): any
    local h = hour or 12
    local period_idx = if h < 12 then 1 elseif h < 18 then 2 else 3
    local period = Data.ROUTINE_PERIODS[period_idx]
    local seed = id_hash(record.id) + period_idx * 97
    local spot = Data.ROUTINE_SPOTS[(seed) % #Data.ROUTINE_SPOTS + 1]
    local act = Data.ROUTINE_ACTS[(seed + record.rank * 5) % #Data.ROUTINE_ACTS + 1]
    local district = Data.district(record.district_id)
    return {
        period = period,
        spot = spot,
        activity = act,
        district_id = district.id,
        district_name = district.name,
        text = string.format("%s at %s in %s", act, spot, district.name),
    }
end

function World.get_hideout(world: any, hideout_id: string?): any?
    if hideout_id == nil then
        return nil
    end
    return world.hideouts[hideout_id]
end

function World.hideout_for_faction(world: any, faction_id: string): any?
    for _, hideout_id in ipairs(world.hideout_order or {}) do
        local hideout = world.hideouts[hideout_id]
        if hideout ~= nil and hideout.faction_id == faction_id then
            return hideout
        end
    end
    return nil
end

function World.hideout_for_district(world: any, district_id: string): any?
    for _, hideout_id in ipairs(world.hideout_order or {}) do
        local hideout = world.hideouts[hideout_id]
        if hideout ~= nil and hideout.district_id == district_id then
            return hideout
        end
    end
    return nil
end

function World.reveal_hideout(world: any, hideout_id: string, day: number?): any?
    local hideout = world.hideouts[hideout_id]
    if hideout == nil then
        return nil
    end
    if not hideout.discovered then
        hideout.discovered = true
        local d = day or world.day
        World.add_chronicle(world, "hideout", string.format("You found %s, held by the %s in %s.", hideout.name, Data.faction(hideout.faction_id).name, Data.district(hideout.district_id).name), d)
    end
    return hideout
end

function World.hit_operation(world: any, hideout_id: string, day: number?): (any?, string?)
    local hideout = world.hideouts[hideout_id]
    if hideout == nil then
        return nil, "hideout_not_found"
    end
    local d = day or world.day
    if hideout.last_hit_day == d then
        return nil, "already_hit_today"
    end
    hideout.discovered = true
    hideout.last_hit_day = d
    local loot_product = math.min(hideout.product, Data.HIDEOUT_LOOT_PRODUCT_CAP, math.floor(hideout.product * Data.HIDEOUT_LOOT_FRACTION))
    local loot_cash = math.min(hideout.cash, Data.HIDEOUT_LOOT_CASH_CAP, math.floor(hideout.cash * Data.HIDEOUT_LOOT_FRACTION))
    hideout.product = math.max(0, hideout.product - loot_product)
    hideout.cash = math.max(0, hideout.cash - loot_cash)
    local faction = world.factions[hideout.faction_id]
    if faction ~= nil then
        faction.product = math.max(0, faction.product - loot_product)
        faction.cash = math.max(0, faction.cash - loot_cash)
    end
    local leader = World.faction_leader(world, hideout.faction_id)
    local deed_event: any = nil
    if leader ~= nil then
        deed_event = World.apply_deed(world, { kind = "robbery", target_id = leader.id, day = d, scale = 1.5, note = "hideout hit" })
    end
    local fname = Data.faction(hideout.faction_id).name
    local dname = Data.district(hideout.district_id).name
    World.add_chronicle(world, "operation", string.format("You hit %s in %s: %d product and $%d taken from the %s.", hideout.name, dname, loot_product, loot_cash, fname), d)
    World.add_news(world, hideout.district_id, string.format("Stash house hit at %s", hideout.name), string.format("Thieves cleaned out %d units of product and about $%d from the %s's %s in %s. No arrests have been made.", loot_product, loot_cash, fname, hideout.name, dname), d)
    return {
        type = "operation_hit",
        hideout_id = hideout.id,
        hideout_name = hideout.name,
        faction_id = hideout.faction_id,
        district_id = hideout.district_id,
        loot_product = loot_product,
        loot_cash = loot_cash,
        record_id = if leader ~= nil then leader.id else nil,
        record_name = if leader ~= nil then leader.name else nil,
        deed = deed_event,
    }, nil
end

function World.capture_hideout(world: any, hideout_id: string, new_faction_id: string, day: number?): any?
    local hideout = world.hideouts[hideout_id]
    if hideout == nil or world.factions[new_faction_id] == nil then
        return nil
    end
    local old_faction_id = hideout.faction_id
    if old_faction_id == new_faction_id then
        return nil
    end
    local d = day or world.day
    hideout.faction_id = new_faction_id
    hideout.discovered = false
    local old_name = Data.faction(old_faction_id).name
    local new_name = Data.faction(new_faction_id).name
    local dname = Data.district(hideout.district_id).name
    World.add_chronicle(world, "war", string.format("The %s seized %s in %s from the %s.", new_name, hideout.name, dname, old_name), d)
    World.add_news(world, hideout.district_id, string.format("%s seizes %s", new_name, hideout.name), string.format("The %s have taken control of %s in %s from the %s after a violent power struggle.", new_name, hideout.name, dname, old_name), d)
    return {
        type = "hideout_seized",
        hideout_id = hideout.id,
        hideout_name = hideout.name,
        from_faction_id = old_faction_id,
        to_faction_id = new_faction_id,
        district_id = hideout.district_id,
    }
end

function World.set_masked(world: any, masked: boolean)
    world.masked = masked == true
end

local function apply_hate_only(world: any, deed: any): any?
    if deed == nil or deed.kind == nil or deed.target_id == nil then
        return nil
    end
    if deed.witness == false then
        return nil
    end
    -- A mask hides the player's face unless a witness saw it anyway (unmasked=true).
    if (deed.masked == true or world.masked == true) and deed.unmasked ~= true then
        return nil
    end
    local def = Data.deed(deed.kind)
    local rec = world.records[deed.target_id]
    if def == nil or rec == nil then
        return nil
    end
    if rec.status ~= "alive" then
        return nil
    end
    local day = deed.day or world.day
    local scale = deed.scale or 1.0
    local amount = scale_amount(def.hate, rec.temper, scale)
    local old_hate = rec.hate
    local new_hate = change_hate(rec, amount, deed.kind, day)
    local old_tier = Data.tier_index(old_hate)
    local new_tier = Data.tier_index(new_hate)
    world.stats.deeds_applied += 1
    if def.hate < 0 then
        world.stats.kindesses += 1
    end
    if amount > 0 then
        rec.stress = clamp((rec.stress or 0) + math.min(20, math.max(1, math.floor(amount * 0.5))), 0, Data.MAX_STRESS)
    elseif amount < 0 then
        rec.stress = clamp((rec.stress or 0) - 5, 0, Data.MAX_STRESS)
    end
    if (deed.kind == "assault" or deed.kind == "killing") and def.hate > 0 then
        World.add_wound(world, rec.id, deed.kind, day)
    end
    if deed.note ~= nil then
        local last = rec.deeds[#rec.deeds]
        if last ~= nil then
            last.note = deed.note
        end
    end
    local event: any = {
        type = "deed",
        record_id = rec.id,
        kind = deed.kind,
        delta = amount,
        old_hate = old_hate,
        new_hate = new_hate,
        old_tier = Data.TIER_ORDER[old_tier],
        new_tier = Data.TIER_ORDER[new_tier],
        record_name = rec.name,
        district_id = rec.district_id,
    }
    if new_tier > old_tier then
        local tier_name = Data.tier_name(Data.TIER_ORDER[new_tier])
        World.add_chronicle(world, "grudge", string.format("%s now carries a %s grudge against you.", rec.name, tier_name), day, rec.id)
        World.add_news(world, rec.district_id, string.format("%s turns %s", rec.name, tier_name), string.format("People close to %s say the %s %s has not forgotten a recent slight.", rec.name, rec.temper, rec.trade), day)
    elseif new_tier < old_tier then
        World.add_chronicle(world, "grudge", string.format("%s lets go of some of the hate.", rec.name), day, rec.id)
    end
    return event
end

function World.apply_deed(world: any, deed: any): any?
    local event = apply_hate_only(world, deed)
    if event == nil then
        return nil
    end
    if deed.kind == "killing" then
        local death_event = World.kill_record(world, event.record_id, "player", deed.day or world.day)
        event.killed = true
        event.death = death_event
    end
    return event
end

local function push_event(events: { any }, ev: any?)
    if ev ~= nil then
        events[#events + 1] = ev
    end
end

function World.fill_faction_vacancy(world: any, faction_id: string, day: number, events: { any }?)
    local f = world.factions[faction_id]
    if f == nil then
        return
    end
    local rng = Rng.new(world.rng_state + day * 131 + #world.record_order)
    for rank = 1, 3 do
        local target = Data.RANK_TARGETS[rank]
        while #f.roster[rank] < target do
            -- Bring up the nearest living member from below; if the whole
            -- lower chain is empty (corrupt/edited save), seat a fresh member
            -- so a leader or officer vacancy can never stay open.
            local donor_rank: number? = nil
            for lower = rank + 1, 4 do
                if #f.roster[lower] > 0 then
                    donor_rank = lower
                    break
                end
            end
            if donor_rank ~= nil then
                local id = table.remove(f.roster[donor_rank], 1)
                f.roster[rank][#f.roster[rank] + 1] = id
                local rec = world.records[id]
                if rec ~= nil then
                    rec.rank = rank
                    rec.promoted_day = day
                    world.stats.promotions += 1
                    local rname = Data.rank_name(rank)
                    World.add_chronicle(world, "promotion", string.format("%s rises to %s of the %s.", rec.name, rname, f.name), day, rec.id)
                    World.add_news(world, rec.district_id, string.format("%s promoted to %s", rec.name, rname), string.format("The %s have moved %s up the ladder to %s.", f.name, rec.name, rname), day)
                    push_event(events, { type = "promotion", record_id = rec.id, faction_id = faction_id, rank = rank, record_name = rec.name })
                end
            else
                local rec = new_record(world, rng, {
                    faction_id = faction_id,
                    district_id = f.home,
                    rank = rank,
                    source = "faction",
                })
                add_to_roster(world, rec)
                local rname = Data.rank_name(rank)
                World.add_chronicle(world, "faction", string.format("%s joins the %s as %s.", rec.name, f.name, rname), day, rec.id)
                push_event(events, { type = "recruit_new", record_id = rec.id, faction_id = faction_id, record_name = rec.name })
            end
        end
    end
    while #f.roster[4] < Data.RANK_TARGETS[4] do
        local rec = new_record(world, rng, {
            faction_id = faction_id,
            district_id = f.home,
            rank = 4,
            source = "faction",
        })
        add_to_roster(world, rec)
        World.add_chronicle(world, "faction", string.format("%s joins the %s as a Soldier.", rec.name, f.name), day, rec.id)
        push_event(events, { type = "recruit_new", record_id = rec.id, faction_id = faction_id, record_name = rec.name })
    end
    world.rng_state = rng.state
end

function World.kill_record(world: any, id: string, cause: string, day: number?): any?
    local rec = world.records[id]
    if rec == nil or rec.status == "dead" then
        return nil
    end
    local d = day or world.day
    local prev_status = rec.status
    rec.status = "dead"
    rec.death_day = d
    rec.death_cause = cause
    rec.last_day = d
    world.stats.deaths += 1
    local faction_id = rec.faction_id
    remove_from_roster(world, faction_id, id)
    if prev_status == "recruited" then
        for i = #world.recruits, 1, -1 do
            if world.recruits[i] == id then
                table.remove(world.recruits, i)
            end
        end
    end
    if world.active_encounter ~= nil and world.active_encounter.record_id == id then
        world.active_encounter = nil
        world.stats.encounters_resolved += 1
    end
    local district = Data.district(rec.district_id)
    local cause_text = "at the hands of the player"
    if cause == "faction_war" then
        cause_text = "in a gang skirmish"
    elseif cause == "kin_killed" then
        cause_text = "in a revenge killing"
    end
    local death_event: any = {
        type = "death",
        record_id = id,
        record_name = rec.name,
        cause = cause,
        district_id = rec.district_id,
        faction_id = faction_id,
    }
    World.add_chronicle(world, "death", string.format("%s was killed in %s, %s.", rec.name, district.name, cause_text), d, id)
    World.add_news(world, rec.district_id, string.format("%s killed in %s", rec.name, district.name), string.format("%s, a %s %s, was found dead %s. The %s has not commented.", rec.name, rec.temper, rec.trade, cause_text, Data.faction(faction_id).name), d)

    -- Schedule a street memorial for the next day.
    local memorials = world.memorials
    if memorials == nil then
        memorials = {}
        world.memorials = memorials
    end
    memorials[#memorials + 1] = {
        id = "m_" .. id .. "_" .. tostring(d),
        record_id = id,
        record_name = rec.name,
        district_id = rec.district_id,
        faction_id = faction_id,
        day = d + 1,
        done = false,
    }
    while #memorials > Data.MAX_MEMORIALS do
        table.remove(memorials, 1)
    end

    -- Social propagation: kin and friends inherit part of the grudge.
    local rels = copy_list(rec.relations)
    local inherited_events: { any } = {}
    for _, rel in ipairs(rels) do
        local other = world.records[rel.id]
        if other ~= nil and other.status == "alive" then
            if rel.kind == "kin" or rel.kind == "friend" then
                local ev = World.apply_deed(world, {
                    kind = "kin_killed",
                    target_id = other.id,
                    day = d,
                    scale = rel.strength or 0.6,
                    note = "killed " .. rec.name,
                })
                push_event(inherited_events, ev)
                World.add_chronicle(world, "grudge", string.format("%s blames you for the death of %s.", other.name, rec.name), d, other.id)
                World.add_news(world, other.district_id, string.format("%s mourns %s", other.name, rec.name), string.format("Friends of %s say %s is taking the death of %s personally.", rec.name, other.name, rec.name), d)
            elseif rel.kind == "rival" then
                World.add_chronicle(world, "social", string.format("%s, a rival of %s, was seen smiling today.", other.name, rec.name), d, other.id)
            end
        end
    end
    death_event.inherited = inherited_events

    -- Succession and backfill for the faction.
    local fill_events: { any } = {}
    World.fill_faction_vacancy(world, faction_id, d, fill_events)
    death_event.succession = fill_events
    return death_event
end

-- ---------------------------------------------------------------------------
-- Interrogation, messages and recruits
-- ---------------------------------------------------------------------------

function World.interrogate(world: any, target_id: string, question_id: string, day: number?): (any?, string?)
    local rec = world.records[target_id]
    if rec == nil or rec.status ~= "alive" then
        return nil, "target_unavailable"
    end
    local d = day or world.day
    local faction = world.factions[rec.faction_id]
    local fdef = Data.faction(rec.faction_id)
    local leader = World.faction_leader(world, rec.faction_id)
    local text = ""
    if question_id == "leader" then
        if leader ~= nil and leader.id == rec.id then
            text = string.format("I am the leader of the %s. Nobody above me.", fdef.name)
        elseif leader ~= nil then
            text = string.format("%s runs the %s. You will find him around %s.", leader.name, fdef.name, Data.district(leader.district_id).name)
        else
            text = "There is no leader. Not today."
        end
    elseif question_id == "stash" then
        if faction == nil then
            text = string.format("The %s keeps its books close. Nobody knows the stash.", fdef.name)
        else
            text = string.format("The %s moves %d units of product through %s and keeps about $%d in cash.", fdef.name, faction.product, Data.district(fdef.home).name, faction.cash)
        end
    elseif question_id == "plans" then
        local targets: { string } = {}
        for _, other_id in ipairs(world.faction_order) do
            if other_id ~= rec.faction_id then
                local rel = if faction ~= nil then (faction.relations[other_id] or 0) else 0
                if rel <= -40 then
                    targets[#targets + 1] = string.format("%s (%d)", Data.faction(other_id).name, rel)
                end
            end
        end
        if #targets == 0 then
            text = string.format("No open wars today. The %s is keeping its head down.", fdef.name)
        else
            text = "We have scores to settle with " .. table.concat(targets, ", ") .. "."
        end
    elseif question_id == "grudge" then
        local last = rec.deeds[#rec.deeds]
        if last == nil then
            text = "You have not crossed me yet. Keep it that way."
        else
            local deed_def = Data.deed(last.kind)
            local deed_label = if deed_def ~= nil then deed_def.label else tostring(last.kind)
            text = string.format("You %s and now I carry a %s grudge. Hate: %d.", deed_label:lower(), Data.tier_name(Data.tier_for_hate(rec.hate)):lower(), rec.hate)
        end
    elseif question_id == "need" then
        text = string.format("I need %s. My goal: %s. Stress: %d out of %d.", rec.need or "money", rec.goal or "climb the ranks", rec.stress or 0, Data.MAX_STRESS)
    else
        return nil, "unknown_question"
    end
    rec.interrogated = true
    rec.last_day = d
    World.add_chronicle(world, "interrogation", string.format("You interrogated %s about %s.", rec.name, question_id), d, rec.id)
    return {
        type = "interrogation",
        record_id = rec.id,
        record_name = rec.name,
        question_id = question_id,
        text = text,
        faction_id = rec.faction_id,
    }, nil
end

function World.send_message(world: any, target_id: string, action: string, day: number?): (any?, string?)
    local rec = world.records[target_id]
    if rec == nil or rec.status ~= "alive" then
        return nil, "target_unavailable"
    end
    if action ~= "peace" and action ~= "threaten" and action ~= "payoff" then
        return nil, "unknown_action"
    end
    local d = day or world.day
    local kind = if action == "peace" then "peace_offer" elseif action == "threaten" then "threaten" else "payoff"
    -- Burner messages are sent directly to the target; a mask hides your face
    -- on the street, it does not stop you from texting someone.
    local ev = World.apply_deed(world, { kind = kind, target_id = target_id, day = d, unmasked = true })
    if ev == nil then
        return nil, "deed_failed"
    end
    if action == "peace" then
        rec.truce_until_day = d + 3
        rec.hate = math.min(rec.hate, Data.TIER_RESENTFUL - 1)
        rec.paid_off = false
    elseif action == "payoff" then
        rec.truce_until_day = d + 3
        rec.paid_off = true
    else
        rec.truce_until_day = 0
        rec.paid_off = false
    end
    World.add_chronicle(world, "message", string.format("You sent a message to %s (%s).", rec.name, action), d, rec.id)
    return { type = "message", action = action, record_id = rec.id, record_name = rec.name, event = ev, hate = rec.hate }, nil
end

function World.recruit_record(world: any, target_id: string, day: number?): (any?, string?)
    local rec = world.records[target_id]
    if rec == nil or rec.status ~= "alive" then
        return nil, "target_unavailable"
    end
    local d = day or world.day
    if world.active_encounter ~= nil and world.active_encounter.record_id == target_id then
        world.active_encounter = nil
        world.cooldowns[target_id] = d + 2
        world.stats.encounters_resolved += 1
    end
    remove_from_roster(world, rec.faction_id, target_id)
    rec.status = "recruited"
    rec.recruited_day = d
    rec.last_day = d
    rec.hate = math.min(rec.hate, 15)
    world.recruits[#world.recruits + 1] = target_id
    world.recruits = copy_list(world.recruits)
    -- A recruited officer leaves a real vacancy: the crew promotes up the
    -- chain and backfills its last seat, just like a death in the roster.
    local fill_events: { any } = {}
    World.fill_faction_vacancy(world, rec.faction_id, d, fill_events)
    World.add_chronicle(world, "recruit", string.format("%s has turned and rides with you.", rec.name), d, rec.id)
    World.add_news(world, rec.district_id, string.format("%s turns on old crew", rec.name), string.format("%s, once of the %s, has been seen riding with a new crew.", rec.name, Data.faction(rec.faction_id).name), d)
    return { type = "recruit", record_id = rec.id, record_name = rec.name, succession = fill_events }, nil
end

function World.release_recruit(world: any, target_id: string, day: number?): (any?, string?)
    local rec = world.records[target_id]
    if rec == nil or rec.status ~= "recruited" then
        return nil, "not_recruited"
    end
    local d = day or world.day
    rec.status = "alive"
    rec.hate = math.min(rec.hate, 10)
    rec.last_day = d
    -- A released recruit rejoins at the bottom of the crew; their old seat
    -- was already filled by succession when they were recruited.
    rec.rank = 4
    for i = #world.recruits, 1, -1 do
        if world.recruits[i] == target_id then
            table.remove(world.recruits, i)
        end
    end
    add_to_roster(world, rec)
    World.add_chronicle(world, "recruit", string.format("%s has been let go.", rec.name), d, rec.id)
    return { type = "release_recruit", record_id = rec.id, record_name = rec.name }, nil
end

-- ---------------------------------------------------------------------------
-- Encounters
-- ---------------------------------------------------------------------------

function World.encounter_eligible(world: any, rec: any, ctx: any): boolean
    if rec == nil or rec.status ~= "alive" then
        return false
    end
    if rec.hate < Data.TIER_RESENTFUL then
        return false
    end
    local day = ctx.day or world.day
    if (rec.truce_until_day or 0) >= day then
        return false
    end
    local cd = world.cooldowns[rec.id]
    if cd ~= nil and cd > day then
        return false
    end
    if not ctx.allow_any and ctx.district_id ~= nil and rec.district_id ~= ctx.district_id then
        return false
    end
    if world.active_encounter ~= nil and world.active_encounter.record_id == rec.id then
        return false
    end
    return true
end

function World.select_encounter(world: any, ctx: any): string?
    if world.active_encounter ~= nil or ctx.in_mission == true or ctx.encounters_enabled == false then
        return nil
    end
    local best_id: string? = nil
    local best_score = -math.huge
    for _, id in ipairs(world.record_order) do
        local rec = world.records[id]
        if World.encounter_eligible(world, rec, ctx) then
            local tier_idx = Data.tier_index(rec.hate)
            local score = rec.hate + tier_idx * 10
            if score > best_score then
                best_score = score
                best_id = id
            end
        end
    end
    return best_id
end

-- Nerve / morale score (0-100): temper, hate, squad imbalance and fists-only.
function World.nerve_score(rec: any, ctx: any?): number
    if rec == nil then
        return 50
    end
    local c = ctx or {}
    local score = 50
    score += Data.NERVE_TEMPER[rec.temper or "Drifter"] or 0
    local hate = tonumber(rec.hate) or 0
    score += math.floor(math.max(0, hate - Data.TIER_RESENTFUL) * 0.4)
    if (rec.rank or 4) == 1 then
        score += 10
    end
    score += ((tonumber(c.allies) or 0) - (tonumber(c.player_backup) or 0)) * 8
    if c.fists_only == true then
        if rec.temper == "Coward" then
            score -= 8
        elseif rec.temper == "Hothead" then
            score += 6
        end
    end
    if score < 0 then
        score = 0
    elseif score > 100 then
        score = 100
    end
    return math.floor(score)
end

function World.nerve_state(score: number): string
    if score >= Data.NERVE_HOLD then
        return "hold"
    elseif score < Data.NERVE_BREAK then
        return "break"
    end
    return "waver"
end

function World.standoff_demand(world: any, rec: any, allies_count: number?): any
    local name = if rec ~= nil then tostring(rec.name) else "They"
    local temper = if rec ~= nil then tostring(rec.temper or "Drifter") else "Drifter"
    local rank = if rec ~= nil then (rec.rank or 4) else 4
    if temper == "Greedy" then
        local amount = 15 + rank * 10
        return { kind = "toll", amount = amount, text = string.format("%s wants $%d to let it go.", name, amount) }
    elseif temper == "Hothead" then
        return { kind = "fight", amount = 0, text = string.format("%s is here to settle it.", name) }
    elseif temper == "Proud" then
        return { kind = "apology", amount = 0, text = string.format("%s wants an apology, in front of everyone.", name) }
    elseif temper == "Coward" then
        return { kind = "warning", amount = 0, text = string.format("%s is nervous and wants you to walk away. %d with them.", name, math.max(0, allies_count or 0)) }
    end
    return { kind = "warning", amount = 0, text = string.format("%s tells you to stay out of %s.", name, Data.district(rec ~= nil and rec.district_id or nil).name) }
end

function World.encounter_variant(world: any, rec: any, hour: number?): any
    local list = Data.ENCOUNTER_VARIANTS
    local h = hour or 12
    local seed = id_hash(if rec ~= nil then tostring(rec.id) else "x") + h * 7 + (world ~= nil and (world.day or 1) or 1) * 31
    local idx = (seed % #list) + 1
    local def = list[idx]
    local name = if rec ~= nil then tostring(rec.name) else "They"
    return { id = def.id, label = def.label, text = string.format(def.text, name) }
end

-- Deterministic fists-only roll for a new encounter (never mutates rng_state).
function World.roll_fists_only(world: any, rec: any, chance: number?): boolean
    local p = tonumber(chance) or 0.0
    if p <= 0 then
        return false
    end
    if p >= 1 then
        return true
    end
    local seed = id_hash(if rec ~= nil then tostring(rec.id) else "x") + (world.day or 1) * 53 + ((world.stats or {}).encounters_started or 0) * 17
    local rng = Rng.new(seed)
    return Rng.float(rng) < p
end

-- Aftermath loot: stripped from the target crew's treasury/stock (not invented).
function World.aftermath_loot(world: any, rec: any, source: string, day: number?): any
    local amount = { cash = 0, product = 0 }
    if rec == nil then
        return amount
    end
    local faction = (world.factions or {})[rec.faction_id]
    if faction == nil then
        return amount
    end
    local rank = rec.rank or 4
    local cash = math.min(tonumber(faction.cash) or 0, Data.ENCOUNTER_LOOT_CASH_BY_RANK[rank] or 25)
    local product = math.min(tonumber(faction.product) or 0, Data.ENCOUNTER_LOOT_PRODUCT_BY_RANK[rank] or 1)
    cash = math.max(0, math.floor(cash))
    product = math.max(0, math.floor(product))
    faction.cash = math.max(0, (tonumber(faction.cash) or 0) - cash)
    faction.product = math.max(0, (tonumber(faction.product) or 0) - product)
    if world.stats ~= nil then
        world.stats.loot_cash = (world.stats.loot_cash or 0) + cash
        world.stats.loot_product = (world.stats.loot_product or 0) + product
    end
    if cash > 0 or product > 0 then
        World.add_chronicle(world, "loot", string.format("You took $%d and %d product from %s (%s).", cash, product, rec.name, tostring(source)), day or world.day, rec.id)
    end
    amount.cash = cash
    amount.product = product
    return amount
end

function World.begin_encounter(world: any, record_id: string, day: number?, opts: any?): any?
    local rec = world.records[record_id]
    if rec == nil or rec.status ~= "alive" or world.active_encounter ~= nil then
        return nil
    end
    local o = opts or {}
    local d = day or world.day
    -- Squad: higher hate tiers bring allies from the same faction (Vengeful 1, Murderous 2).
    local max_allies = Data.SQUAD_ALLY_BY_TIER[Data.tier_for_hate(rec.hate)] or 0
    local ally_ids: { string } = {}
    if max_allies > 0 then
        local candidates: { string } = {}
        for _, mid in ipairs(World.faction_member_ids(world, rec.faction_id)) do
            local m = world.records[mid]
            if m ~= nil and m.status == "alive" and mid ~= rec.id then
                candidates[#candidates + 1] = mid
            end
        end
        -- faction_member_ids lists Leader..Soldier; take Soldiers/Captains first.
        for idx = #candidates, 1, -1 do
            if #ally_ids < max_allies then
                ally_ids[#ally_ids + 1] = candidates[idx]
            end
        end
    end
    local standoff_seconds = tonumber(o.standoff_seconds) or 0.0
    local fists_only = o.fists_only == true
    local variant = World.encounter_variant(world, rec, o.hour)
    local demand = World.standoff_demand(world, rec, #ally_ids)
    local backup = math.max(0, math.floor(tonumber(o.player_backup) or 0))
    local nerve = World.nerve_score(rec, { allies = #ally_ids, player_backup = backup, fists_only = fists_only })
    world.active_encounter = {
        record_id = record_id,
        started_day = d,
        state = "approaching",
        record_name = rec.name,
        district_id = rec.district_id,
        ally_ids = ally_ids,
        phase = if standoff_seconds > 0 then "standoff" else "approach",
        fists_only = fists_only,
        variant = variant.id,
        variant_text = variant.text,
        demand_kind = demand.kind,
        demand_text = demand.text,
        nerve = nerve,
        player_backup = backup,
    }
    world.stats.encounters_started = (world.stats.encounters_started or 0) + 1
    if standoff_seconds > 0 then
        world.stats.standoffs = (world.stats.standoffs or 0) + 1
    end
    World.add_chronicle(world, "encounter", string.format("%s is coming for you in %s.", rec.name, Data.district(rec.district_id).name), d, record_id)
    return world.active_encounter
end

local function active_nerve(world: any, active: any, rec: any): (number, string)
    local score = World.nerve_score(rec, {
        allies = #(active.ally_ids or {}),
        player_backup = active.player_backup or 0,
        fists_only = active.fists_only == true,
    })
    active.nerve = score
    return score, World.nerve_state(score)
end

-- Prompt press during standoff: de-escalate. A broken or wavering (below
-- Vengeful) nemesis accepts and the runtime resolves "talked_down"; otherwise
-- the standoff turns into a fight.
function World.standoff_talk(world: any, day: number?): any?
    local active = world.active_encounter
    if active == nil or active.phase ~= "standoff" then
        return nil
    end
    local rec = world.records[active.record_id]
    if rec == nil or rec.status ~= "alive" then
        return nil
    end
    local d = day or world.day
    local score, state = active_nerve(world, active, rec)
    local accepted = state == "break" or (state ~= "hold" and (rec.hate or 0) < Data.TIER_VENGEFUL)
    if accepted then
        return {
            type = "standoff",
            action = "talk_down",
            accepted = true,
            outcome = "talked_down",
            record_id = rec.id,
            record_name = rec.name,
            nerve = score,
            nerve_state = state,
            text = string.format("%s listens and backs down.", rec.name),
        }
    end
    active.phase = "fight"
    World.add_chronicle(world, "standoff", string.format("%s refused to back down from your standoff in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    return {
        type = "standoff",
        action = "talk_down",
        accepted = false,
        record_id = rec.id,
        record_name = rec.name,
        nerve = score,
        nerve_state = state,
        text = string.format("%s isn't backing down.", rec.name),
    }
end

-- F9 during standoff: provoke / shake down. A broken nemesis surrenders and
-- the runtime resolves "surrendered" (loot, left alive); otherwise a fight.
function World.standoff_provoke(world: any, day: number?): any?
    local active = world.active_encounter
    if active == nil or active.phase ~= "standoff" then
        return nil
    end
    local rec = world.records[active.record_id]
    if rec == nil or rec.status ~= "alive" then
        return nil
    end
    local d = day or world.day
    local score, state = active_nerve(world, active, rec)
    if state == "break" then
        return {
            type = "standoff",
            action = "provoke",
            accepted = true,
            outcome = "surrendered",
            record_id = rec.id,
            record_name = rec.name,
            nerve = score,
            nerve_state = state,
            text = string.format("%s folds and hands over what they have.", rec.name),
        }
    end
    active.phase = "fight"
    World.add_chronicle(world, "standoff", string.format("%s squares up after you provoked them in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    return {
        type = "standoff",
        action = "provoke",
        accepted = false,
        escalated = true,
        record_id = rec.id,
        record_name = rec.name,
        nerve = score,
        nerve_state = state,
        text = if active.fists_only == true
            then string.format("%s squares up for a fistfight.", rec.name)
            else string.format("%s squares up, done talking.", rec.name),
    }
end

-- Standoff timer expiry: a broken nerve yields "backed_down"; otherwise the
-- standoff turns into a fight (returns outcome = nil).
function World.standoff_expire(world: any, day: number?): any?
    local active = world.active_encounter
    if active == nil or active.phase ~= "standoff" then
        return nil
    end
    local rec = world.records[active.record_id]
    if rec == nil or rec.status ~= "alive" then
        return nil
    end
    local score, state = active_nerve(world, active, rec)
    if state == "break" then
        return {
            type = "standoff",
            action = "expire",
            outcome = "backed_down",
            record_id = rec.id,
            record_name = rec.name,
            nerve = score,
            nerve_state = state,
            text = string.format("%s loses their nerve and walks away.", rec.name),
        }
    end
    active.phase = "fight"
    return {
        type = "standoff",
        action = "expire",
        outcome = nil,
        escalated = true,
        record_id = rec.id,
        record_name = rec.name,
        nerve = score,
        nerve_state = state,
        text = if active.fists_only == true
            then string.format("%s puts up their fists.", rec.name)
            else string.format("%s makes their move.", rec.name),
    }
end

function World.resolve_encounter(world: any, outcome: string, day: number?): any?
    local active = world.active_encounter
    if active == nil then
        return nil
    end
    local rec = world.records[active.record_id]
    local d = day or world.day
    local valid = {
        killed = true, survived = true, escaped = true, player_died = true, aborted = true,
        talked_down = true, backed_down = true, surrendered = true,
    }
    if not valid[outcome] then
        return nil
    end
    local phase_before = active.phase
    local fists_only = active.fists_only == true
    local variant = active.variant
    local demand_text = active.demand_text
    world.active_encounter = nil
    if rec == nil then
        return nil
    end
    local cooldown_days = if outcome == "aborted" then 1 elseif outcome == "talked_down" then 3 else 2
    world.cooldowns[rec.id] = d + cooldown_days
    world.stats.encounters_resolved = (world.stats.encounters_resolved or 0) + 1
    local event: any = {
        type = "encounter_resolved",
        outcome = outcome,
        record_id = rec.id,
        record_name = rec.name,
        district_id = rec.district_id,
        phase = phase_before,
        fists_only = fists_only,
        variant = variant,
        demand_text = demand_text,
    }
    if outcome == "killed" then
        local death = World.kill_record(world, rec.id, "player_encounter", d)
        event.death = death
        local loot = World.aftermath_loot(world, rec, "killed", d)
        event.loot_cash = loot.cash
        event.loot_product = loot.product
        World.add_chronicle(world, "encounter", string.format("You killed %s in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    elseif outcome == "talked_down" then
        rec.hate = clamp((rec.hate or 0) - 5, 0, 100)
        rec.last_day = d
        world.stats.talked_downs = (world.stats.talked_downs or 0) + 1
        World.add_chronicle(world, "standoff", string.format("%s backed down after a standoff in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    elseif outcome == "backed_down" then
        world.stats.talked_downs = (world.stats.talked_downs or 0) + 1
        World.add_chronicle(world, "standoff", string.format("%s lost their nerve and walked away in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    elseif outcome == "surrendered" then
        world.stats.surrenders = (world.stats.surrenders or 0) + 1
        local loot = World.aftermath_loot(world, rec, "surrendered", d)
        event.loot_cash = loot.cash
        event.loot_product = loot.product
        local ev = apply_hate_only(world, { kind = "threaten", target_id = rec.id, day = d, scale = 0.5, witness = true, note = "surrendered after standoff" })
        event.deed = ev
        World.add_chronicle(world, "standoff", string.format("%s surrendered to you in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    elseif outcome == "survived" then
        local scar = Data.SCAR_NAMES[(#rec.scars % #Data.SCAR_NAMES) + 1]
        rec.scars[#rec.scars + 1] = scar
        while #rec.scars > Data.MAX_SCARS do
            table.remove(rec.scars, 1)
        end
        local ev = apply_hate_only(world, { kind = "assault", target_id = rec.id, day = d, scale = 1.0, witness = true, note = "survived encounter" })
        event.deed = ev
        event.scar = scar
        World.add_chronicle(world, "survival", string.format("%s survived you in %s and now carries a %s.", rec.name, Data.district(rec.district_id).name, scar), d, rec.id)
        World.add_news(world, rec.district_id, string.format("%s survives ambush", rec.name), string.format("%s was treated for a %s after a confrontation in %s. Police have no suspects.", rec.name, scar, Data.district(rec.district_id).name), d)
    elseif outcome == "escaped" then
        local ev = apply_hate_only(world, { kind = "assault", target_id = rec.id, day = d, scale = 0.5, witness = true, note = "escaped encounter" })
        event.deed = ev
        World.add_chronicle(world, "encounter", string.format("%s got away from you in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    elseif outcome == "player_died" then
        local ev = apply_hate_only(world, { kind = "assault", target_id = rec.id, day = d, scale = 0.8, witness = true, note = "player lost encounter" })
        event.deed = ev
        World.add_chronicle(world, "encounter", string.format("%s got the better of you in %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    elseif outcome == "aborted" then
        World.add_chronicle(world, "encounter", string.format("%s slipped back into %s.", rec.name, Data.district(rec.district_id).name), d, rec.id)
    end
    return event
end

function World.declare_war(world: any, a_id: string, b_id: string, day: number?): any?
    if a_id == b_id or world.factions[a_id] == nil or world.factions[b_id] == nil then
        return nil
    end
    local d = day or world.day
    World.set_faction_relation(world, a_id, b_id, -75)
    local a_name = Data.faction(a_id).name
    local b_name = Data.faction(b_id).name
    local text = string.format("The %s declared war on the %s.", a_name, b_name)
    World.add_chronicle(world, "war", text, d)
    World.add_news(world, Data.faction(a_id).home, string.format("%s declares war on %s", a_name, b_name), text, d)
    World.add_news(world, Data.faction(b_id).home, string.format("%s declares war on %s", a_name, b_name), text, d)
    return { type = "war_declared", a_faction_id = a_id, b_faction_id = b_id, day = d, text = text }
end

function World.faction_territory(world: any, faction_id: string): number
    local n = 0
    for _, hideout_id in ipairs(world.hideout_order or {}) do
        local hideout = world.hideouts[hideout_id]
        if hideout ~= nil and hideout.faction_id == faction_id then
            n += 1
        end
    end
    return n
end

function World.cancel_encounter(world: any): string?
    local active = world.active_encounter
    if active == nil then
        return nil
    end
    world.active_encounter = nil
    return active.record_id
end

-- ---------------------------------------------------------------------------
-- Daily simulation and newspapers
-- ---------------------------------------------------------------------------

function World.publish_newspapers(world: any, day: number?, rng: any?)
    local d = day or world.day
    local r = rng or Rng.new(world.rng_state)
    local by_district: { [string]: { any } } = {}
    for _, q in ipairs(world.news_queue) do
        local list = by_district[q.district_id]
        if list == nil then
            list = {}
            by_district[q.district_id] = list
        end
        list[#list + 1] = q
    end
    for _, dist in ipairs(Data.DISTRICTS) do
        local list = by_district[dist.id] or {}
        local articles: { any } = {}
        -- newest first
        for i = #list, 1, -1 do
            if #articles < Data.MAX_ARTICLES_PER_PAPER then
                articles[#articles + 1] = {
                    headline = list[i].headline,
                    text = list[i].text,
                    day = list[i].day,
                }
            end
        end
        if #articles == 0 then
            local filler = Rng.pick(r, Data.NEWSPAPER_FILLERS) or "All quiet tonight."
            articles[1] = { headline = "All quiet on the strip", text = filler, day = d }
        end
        world.newspapers[dist.id] = {
            district_id = dist.id,
            name = dist.paper,
            day = d,
            articles = articles,
        }
    end
    world.news_queue = {}
    world.rng_state = r.state
end

function World.advance_day(world: any, target_day: number?): { any }
    local day = target_day or (world.day + 1)
    if day <= world.day and target_day ~= nil then
        return {}
    end
    if target_day ~= nil then
        day = target_day
    end
    world.day = day
    local rng = Rng.new(world.rng_state + day * 7919)
    local events: { any } = {}

    -- 1. Grudges cool slowly when left alone.
    for _, id in ipairs(world.record_order) do
        local rec = world.records[id]
        if rec ~= nil and rec.status == "alive" and rec.hate > 0 and (rec.last_deed_day or 0) < day - 1 then
            local temper = Data.temper(rec.temper)
            local cool = temper.cool_rate or 1
            if cool > 0 and rec.hate > 0 then
                local old_tier = Data.tier_index(rec.hate)
                rec.hate = math.max(0, rec.hate - cool)
                local new_tier = Data.tier_index(rec.hate)
                if new_tier < old_tier then
                    World.add_chronicle(world, "grudge", string.format("%s's grudge cools for now.", rec.name), day, rec.id)
                end
            end
        end
    end

    -- 2. Faction economy, hideouts and wars.
    for i = 1, #world.faction_order do
        local fid = world.faction_order[i]
        local f = world.factions[fid]
        f.product = clamp(f.product + Rng.int(rng, 1, 4), 0, 250)
        f.cash = clamp(f.cash + Rng.int(rng, 10, 35), 0, 5000)
        -- Agenda shapes daily growth.
        if f.agenda == "money" then
            f.cash = clamp(f.cash + Rng.int(rng, 20, 50), 0, 5000)
            f.product = clamp(f.product + Rng.int(rng, 1, 3), 0, 250)
        elseif f.agenda == "hold" then
            f.product = clamp(f.product + Rng.int(rng, 2, 5), 0, 250)
        elseif f.agenda == "expand" or f.agenda == "revenge" then
            f.product = clamp(f.product + Rng.int(rng, 1, 3), 0, 250)
        end
        for j = i + 1, #world.faction_order do
            local oid = world.faction_order[j]
            local other = world.factions[oid]
            local rel = f.relations[oid] or 0
            if rel <= -60 then
                local strike_chance = 0.45
                if f.agenda == "revenge" or other.agenda == "revenge" then
                    strike_chance = 0.55
                elseif f.agenda == "hold" and other.agenda == "hold" then
                    strike_chance = 0.30
                end
                if Rng.chance(rng, strike_chance) then
                    local aggressor_id = if Rng.chance(rng, 0.5) then fid else oid
                    local defender_id = if aggressor_id == fid then oid else fid
                    local defender = world.factions[defender_id]
                    local members: { string } = {}
                    for _, id in ipairs(World.faction_member_ids(world, defender_id)) do
                        local r = world.records[id]
                        if r ~= nil and r.status == "alive" then
                            members[#members + 1] = id
                        end
                    end
                    local victim_id = Rng.pick(rng, members)
                    if victim_id ~= nil then
                        local victim = world.records[victim_id]
                        World.set_faction_relation(world, fid, oid, math.max(-100, rel - 5))
                        local victim_faction = victim.faction_id
                        local victim_district = victim.district_id
                        local victim_name = victim.name
                        local death = World.kill_record(world, victim_id, "faction_war", day)
                        World.add_chronicle(world, "war", string.format("Skirmish: the %s hit the %s. %s was killed.", Data.faction(aggressor_id).name, Data.faction(defender_id).name, victim_name), day, victim_id)
                        World.add_news(world, victim_district, string.format("Gang war claims %s", victim_name), string.format("A skirmish between the %s and the %s left %s dead in %s.", Data.faction(aggressor_id).name, Data.faction(defender_id).name, victim_name, Data.district(victim_district).name), day)
                        events[#events + 1] = { type = "war_skirmish", aggressor = aggressor_id, defender = defender_id, record_id = victim_id, record_name = victim_name, death = death }
                        local defender_hideout = World.hideout_for_faction(world, defender_id)
                        if defender_hideout ~= nil then
                            local capture_chance = 0.15
                            if world.factions[aggressor_id].agenda == "expand" then
                                capture_chance = 0.45
                            elseif world.factions[aggressor_id].agenda == "revenge" then
                                capture_chance = 0.25
                            end
                            if Rng.chance(rng, capture_chance) then
                                local captured = World.capture_hideout(world, defender_hideout.id, aggressor_id, day)
                                if captured ~= nil then
                                    events[#events + 1] = captured
                                end
                            end
                        end
                    end
                else
                    World.set_faction_relation(world, fid, oid, math.min(0, rel + 1))
                end
            elseif rel < 0 and f.agenda ~= "hold" and other.agenda ~= "hold" and Rng.chance(rng, 0.25) then
                World.set_faction_relation(world, fid, oid, rel + 1)
            elseif rel > 0 and Rng.chance(rng, 0.25) then
                World.set_faction_relation(world, fid, oid, rel - 1)
            end
        end
    end

    for _, hideout_id in ipairs(world.hideout_order or {}) do
        local hideout = world.hideouts[hideout_id]
        if hideout ~= nil then
            hideout.product = clamp(hideout.product + Rng.int(rng, 0, 2), 0, 150)
            hideout.cash = clamp(hideout.cash + Rng.int(rng, 5, 20), 0, 3000)
            local owner = world.factions[hideout.faction_id]
            if owner ~= nil and owner.agenda == "hold" then
                hideout.product = clamp(hideout.product + 1, 0, 150)
            end
        end
    end

    -- 3. Street memorials and candlelight vigils for the dead.
    for _, memorial in ipairs(world.memorials or {}) do
        if not memorial.done and day >= (memorial.day or 0) then
            memorial.done = true
            local dname = Data.district(memorial.district_id).name
            local fname = Data.faction(memorial.faction_id).name
            World.add_chronicle(world, "memorial", string.format("A candlelight memorial for %s drew a crowd on the streets of %s.", memorial.record_name, dname), day, memorial.record_id)
            World.add_news(world, memorial.district_id, string.format("Street memorial honors %s", memorial.record_name), string.format("Friends and crewmates from the %s lit candles for %s in %s today.", fname, memorial.record_name, dname), day)
            events[#events + 1] = {
                type = "memorial",
                record_id = memorial.record_id,
                record_name = memorial.record_name,
                district_id = memorial.district_id,
                day = day,
            }
        end
    end

    -- 4. Publish today's papers.
    World.publish_newspapers(world, day, rng)
    world.rng_state = rng.state
    events[#events + 1] = { type = "day_advanced", day = day }
    return events
end

function World.add_days(world: any, n: number): { any }
    local events: { any } = {}
    for _ = 1, n do
        local e = World.advance_day(world)
        for _, ev in ipairs(e) do
            events[#events + 1] = ev
        end
    end
    return events
end

-- ---------------------------------------------------------------------------
-- People registry, greetings, witnesses and street response (RDR2 enRAGE
-- "every stranger becomes a person" adapted to the street)
-- ---------------------------------------------------------------------------

function World.people_count(world: any): number
    return #(world.people_order or {})
end

function World.person_name_taken(world: any, name: string, extra_names: any?): boolean
    for _, r in pairs(world.records or {}) do
        if r.name == name then
            return true
        end
    end
    for _, id in ipairs(world.people_order or {}) do
        local p = (world.people or {})[id]
        if p ~= nil and p.name == name then
            return true
        end
    end
    if type(extra_names) == "table" then
        for n, on in pairs(extra_names) do
            if on ~= false and n == name then
                return true
            end
        end
    end
    return false
end

-- Builds a transient identity for a stranger seen on the street. Does not
-- touch world state or the persistent registry; registration happens only when
-- the player actually deals with the person.
function World.make_person(world: any, seed: number?, opts: any?): any
    local o = opts or {}
    local base_seed = math.floor(tonumber(seed) or world.day or 1)
    local rng = Rng.new(base_seed + (world.people_next_id or 1) * 7919 + #(world.people_order or {}) * 131)
    local district_id = o.district_id or Rng.pick(rng, Data.DISTRICTS).id
    local name: string? = nil
    for _ = 1, 18 do
        local first = Rng.pick(rng, Data.FIRST_NAMES) or "Marcus"
        local last = Rng.pick(rng, Data.LAST_NAMES) or "Vale"
        local candidate = first .. " " .. last
        if not World.person_name_taken(world, candidate, o.taken_names) then
            name = candidate
            break
        end
    end
    if name == nil then
        local first = Rng.pick(rng, Data.FIRST_NAMES) or "Marcus"
        local last = Rng.pick(rng, Data.LAST_NAMES) or "Vale"
        local n = 2
        while n < 99 and World.person_name_taken(world, string.format("%s %s %d", first, last, n), o.taken_names) do
            n += 1
        end
        name = string.format("%s %s %d", first, last, n)
    end
    local family_district = Data.district(Rng.pick(rng, Data.DISTRICTS).id)
    local template = Rng.pick(rng, Data.FAMILY_TEMPLATES) or "has family in %s"
    local faction = Data.faction(Data.district_faction(district_id))
    local person: any = {
        id = nil,
        name = name,
        temper = Rng.pick(rng, Data.TEMPER_ORDER) or "Drifter",
        traits = pick_two_traits(rng),
        quirk = Rng.pick(rng, Data.QUIRKS) or "keeps to himself",
        trade = Rng.pick(rng, Data.TRADES) or "dock worker",
        faith = Rng.pick(rng, Data.FAITHS) or "none",
        family = string.format(string.gsub(template, "%%s", family_district.name)),
        backstory = make_backstory(rng, district_id),
        need = Rng.pick(rng, Data.NEEDS) or "money",
        stress = Rng.int(rng, 10, 40),
        goal = Rng.pick(rng, Data.GOALS) or "climb the ranks",
        district_id = district_id,
        faction_id = faction.id,
        rank = 4,
        model = o.model or Data.MODEL_DEFAULT,
        standing = Data.PERSON_STANDING_NEUTRAL,
        met = 0,
        greet = 0,
        antagonize = 0,
        known = false,
        linked_record_id = nil,
        first_day = world.day,
        last_day = world.day,
    }
    return person
end

local function copy_person(src: any): any
    return {
        id = src.id,
        name = src.name or "Stranger",
        temper = src.temper or "Drifter",
        traits = { (src.traits or {})[1] or "Stoic", (src.traits or {})[2] or "Private" },
        quirk = src.quirk or "",
        trade = src.trade or "worker",
        faith = src.faith or "none",
        family = src.family,
        backstory = src.backstory,
        need = src.need or "money",
        stress = src.stress or 20,
        goal = src.goal or "get by",
        district_id = src.district_id or Data.DISTRICTS[1].id,
        faction_id = src.faction_id or Data.district_faction(src.district_id or Data.DISTRICTS[1].id),
        rank = 4,
        model = src.model or Data.MODEL_DEFAULT,
        standing = clamp(tonumber(src.standing) or Data.PERSON_STANDING_NEUTRAL, Data.PERSON_STANDING_MIN, Data.PERSON_STANDING_MAX),
        met = math.max(0, math.floor(tonumber(src.met) or 0)),
        greet = math.max(0, math.floor(tonumber(src.greet) or 0)),
        antagonize = math.max(0, math.floor(tonumber(src.antagonize) or 0)),
        known = src.known == true,
        linked_record_id = src.linked_record_id,
        first_day = src.first_day or world.day,
        last_day = src.last_day or world.day,
    }
end

-- Prunes the people registry: first strangers never dealt with after
-- PEOPLE_FORGET_DAYS, then (forced or over cap) the least-known faces.
-- People linked to a nemesis record are protected.
function World.forget_people(world: any, day: number?, force: boolean?): number
    local today = day or world.day
    local removed = 0
    local order = world.people_order or {}
    for i = #order, 1, -1 do
        local id = order[i]
        local p = world.people[id]
        if p == nil then
            table.remove(order, i)
        elseif p.linked_record_id == nil and (p.met or 0) <= 0 and (today - (p.last_day or today)) >= Data.PEOPLE_FORGET_DAYS then
            world.people[id] = nil
            table.remove(order, i)
            removed += 1
        end
    end
    while (force == true or #order > Data.MAX_PEOPLE) and #order > 0 do
        local victim_i: number? = nil
        local victim_score = math.huge
        for i, id in ipairs(order) do
            local p = world.people[id]
            if p ~= nil and p.linked_record_id == nil then
                local score = (p.met or 0) * 100 + (p.last_day or 0)
                if score < victim_score then
                    victim_score = score
                    victim_i = i
                end
            end
        end
        if victim_i == nil then
            break
        end
        local vid = order[victim_i]
        world.people[vid] = nil
        table.remove(order, victim_i)
        removed += 1
        if force == true and #order < Data.MAX_PEOPLE then
            break
        end
    end
    return removed
end

function World.register_person(world: any, person: any, day: number?): any?
    if type(person) ~= "table" or type(person.name) ~= "string" then
        return nil
    end
    if world.people == nil then
        world.people = {}
        world.people_order = {}
        world.people_next_id = 1
    end
    local today = day or world.day
    if type(person.id) == "string" and world.people[person.id] ~= nil then
        local existing = world.people[person.id]
        existing.last_day = today
        return existing
    end
    for _, id in ipairs(world.people_order) do
        local existing = world.people[id]
        if existing ~= nil and existing.name == person.name then
            existing.last_day = today
            return existing
        end
    end
    if #world.people_order >= Data.MAX_PEOPLE then
        World.forget_people(world, today, true)
        if #world.people_order >= Data.MAX_PEOPLE then
            return nil
        end
    end
    local entry = copy_person(person)
    entry.id = string.format("p%04d", world.people_next_id or 1)
    world.people_next_id = (world.people_next_id or 1) + 1
    entry.last_day = today
    if entry.first_day == nil then
        entry.first_day = today
    end
    world.people[entry.id] = entry
    world.people_order[#world.people_order + 1] = entry.id
    return entry
end

function World.person_disposition(person: any): string
    local standing = tonumber(person.standing) or Data.PERSON_STANDING_NEUTRAL
    if standing <= Data.HOSTILE_STANDING then
        return "Hostile"
    elseif standing < Data.PERSON_STANDING_NEUTRAL then
        return "Wary"
    elseif standing < Data.FRIENDLY_STANDING then
        return "Neutral"
    elseif standing < 82 then
        return "Warm"
    end
    return "Friendly"
end

function World.person_known(person: any): boolean
    if person == nil then
        return false
    end
    return person.known == true
        or (person.met or 0) >= Data.PEOPLE_KNOWN_MET
        or (person.antagonize or 0) > 0
        or (person.standing or Data.PERSON_STANDING_NEUTRAL) >= Data.FRIENDLY_STANDING
        or person.linked_record_id ~= nil
end

function World.ensure_person_lore(world: any, person: any)
    local rng = Rng.new(id_hash(tostring(person.id or person.name or "p")) + 17)
    if type(person.family) ~= "string" or person.family == "" then
        local family_district = Data.district(Rng.pick(rng, Data.DISTRICTS).id)
        local template = Rng.pick(rng, Data.FAMILY_TEMPLATES) or "has family in %s"
        person.family = string.format(string.gsub(template, "%%s", family_district.name))
    end
    if type(person.backstory) ~= "table" or #person.backstory < 1 then
        person.backstory = make_backstory(rng, person.district_id or Data.DISTRICTS[1].id)
    end
end

function World.greet_person(world: any, person_id: string, day: number?): any?
    local p = (world.people or {})[person_id]
    if p == nil then
        return nil
    end
    local today = day or world.day
    local was_known = World.person_known(p)
    p.standing = clamp((p.standing or Data.PERSON_STANDING_NEUTRAL) + Data.GREET_STANDING, Data.PERSON_STANDING_MIN, Data.PERSON_STANDING_MAX)
    p.met = (p.met or 0) + 1
    p.greet = (p.greet or 0) + 1
    p.last_day = today
    if p.met >= Data.PEOPLE_KNOWN_MET or p.standing >= Data.FRIENDLY_STANDING then
        p.known = true
    end
    if not was_known and World.person_known(p) then
        World.add_chronicle(world, "greet", string.format("You know %s now, a %s %s.", p.name, p.temper, p.trade), today, p.linked_record_id)
    end
    return {
        type = "greet",
        person_id = p.id,
        person_name = p.name,
        standing = p.standing,
        met = p.met,
        known = p.known == true,
        disposition = World.person_disposition(p),
    }
end

function World.antagonize_person(world: any, person_id: string, day: number?): any?
    local p = (world.people or {})[person_id]
    if p == nil then
        return nil
    end
    local today = day or world.day
    local old_standing = p.standing or Data.PERSON_STANDING_NEUTRAL
    p.standing = clamp(old_standing - Data.ANTAGONIZE_STANDING, Data.PERSON_STANDING_MIN, Data.PERSON_STANDING_MAX)
    p.met = (p.met or 0) + 1
    p.antagonize = (p.antagonize or 0) + 1
    p.last_day = today
    p.known = true
    local hostile = p.standing <= Data.HOSTILE_STANDING
    if hostile and old_standing > Data.HOSTILE_STANDING then
        World.add_chronicle(world, "grudge", string.format("%s will not forget how you spoke to them.", p.name), today, p.linked_record_id)
    end
    return {
        type = "antagonize",
        person_id = p.id,
        person_name = p.name,
        standing = p.standing,
        met = p.met,
        hostile = hostile,
        known = true,
        disposition = World.person_disposition(p),
    }
end

-- A known face stops being scenery: it becomes a normal ambient nemesis
-- record with the same name, temper, traits, trade and backstory.
function World.promote_person(world: any, person_id: string, opts: any?): any?
    local p = (world.people or {})[person_id]
    if p == nil then
        return nil
    end
    local o = opts or {}
    local today = o.day or world.day
    if p.linked_record_id ~= nil then
        local existing = world.records[p.linked_record_id]
        if existing ~= nil and existing.status ~= "dead" then
            existing.last_day = today
            return existing
        end
    end
    World.ensure_person_lore(world, p)
    local rec = World.adopt_ambient(world, {
        name = p.name,
        temper = p.temper,
        traits = p.traits,
        trade = p.trade,
        faith = p.faith,
        quirk = p.quirk,
        family = p.family,
        backstory = p.backstory,
        need = p.need,
        stress = p.stress,
        goal = p.goal,
        model = p.model,
        district_id = p.district_id,
        faction_id = o.faction_id,
        hate = o.hate or 0,
        day = today,
        quiet = true,
    })
    if rec == nil then
        return nil
    end
    p.linked_record_id = rec.id
    p.known = true
    p.last_day = today
    if o.quiet ~= true then
        World.add_chronicle(world, "grudge", string.format("%s is no longer a stranger: you have made an enemy.", p.name), today, rec.id)
    end
    return rec
end

-- Deeds seen by nearby named people: each witness loses standing, and a
-- witness who is already linked to a nemesis record nudges that record's hate.
function World.witness_deed(world: any, kind: string, source_name: string, witness_ids: { string }, day: number?): any
    local today = day or world.day
    local base = Data.WITNESS_STANDING
    if kind == "killing" then
        base = Data.WITNESS_STANDING * 2
    elseif kind == "antagonize" then
        base = 4
    end
    local names: { string } = {}
    local record_events: { any } = {}
    local seen: { [string]: boolean } = {}
    for _, wid in ipairs(witness_ids or {}) do
        if #names < Data.WITNESS_MAX and wid ~= nil and not seen[wid] then
            seen[wid] = true
            local p = (world.people or {})[wid]
            if p ~= nil then
                p.standing = clamp((p.standing or Data.PERSON_STANDING_NEUTRAL) - base, Data.PERSON_STANDING_MIN, Data.PERSON_STANDING_MAX)
                p.met = (p.met or 0) + 1
                p.last_day = today
                p.known = true
                names[#names + 1] = p.name
                if p.linked_record_id ~= nil then
                    local rec = world.records[p.linked_record_id]
                    if rec ~= nil and rec.status == "alive" then
                        local ev = apply_hate_only(world, {
                            kind = kind,
                            target_id = rec.id,
                            day = today,
                            witness = true,
                            unmasked = true,
                            scale = 0.35,
                            note = "witnessed what you did to " .. tostring(source_name),
                        })
                        if ev ~= nil then
                            record_events[#record_events + 1] = ev
                        end
                    end
                end
            end
        end
    end
    if #names > 0 then
        World.add_chronicle(world, "witness", string.format("%d witness%s saw what you did to %s.", #names, if #names == 1 then "" else "es", tostring(source_name)), today)
    end
    return {
        type = "witness_spread",
        kind = kind,
        source_name = source_name,
        witnesses = names,
        count = #names,
        record_events = record_events,
    }
end

-- What a hostile known face does when you antagonize them (or push them too far).
function World.street_response(world: any, person: any): any
    local standing = tonumber(person.standing) or Data.PERSON_STANDING_NEUTRAL
    if standing > Data.HOSTILE_STANDING then
        return { kind = "none", hostile = false, text = "", speech = "taunt" }
    end
    local temper = person.temper or "Drifter"
    local name = person.name or "They"
    if temper == "Coward" then
        return { kind = "walk_away", hostile = true, speech = "bye", text = string.format("%s backs off, but keeps watching you.", name) }
    elseif (person.antagonize or 0) >= 2 and standing <= 10 then
        return { kind = "call_backup", hostile = true, speech = "taunt", text = string.format("%s promises to come back with crew.", name) }
    elseif temper == "Hothead" or temper == "Proud" then
        return { kind = "square_up", hostile = true, speech = "insult", text = string.format("%s squares up, ready to swing.", name) }
    elseif temper == "Greedy" then
        return { kind = "demand_payoff", hostile = true, speech = "taunt", text = string.format("%s wants to be paid to forget what you said.", name) }
    end
    return { kind = "talk_back", hostile = true, speech = "taunt", text = string.format("%s talks back and won't back down.", name) }
end

-- Known faces whose routine puts them in the given district during this period.
function World.people_present(world: any, district_id: string, hour: number?): { any }
    local out: { any } = {}
    local h = hour or 12
    for _, pid in ipairs(world.people_order or {}) do
        local p = world.people[pid]
        if p ~= nil and p.district_id == district_id and ((p.met or 0) > 0 or p.linked_record_id ~= nil) then
            p.rank = p.rank or 4
            local routine = World.routine_for(p, h)
            out[#out + 1] = {
                person_id = p.id,
                name = p.name,
                trade = p.trade,
                spot = routine.spot,
                activity = routine.activity,
                text = routine.text,
                period = routine.period,
                district_id = p.district_id,
                linked_record_id = p.linked_record_id,
            }
        end
    end
    return out
end

-- Physical hideout anchor check: hideouts sit at their district's street anchor.
function World.hideout_proximity(world: any, district_id: string, x: number, y: number, radius: number?): any
    local hideout = World.hideout_for_district(world, district_id)
    if hideout == nil then
        return nil
    end
    local d = Data.district(hideout.district_id or district_id)
    local dist = math.sqrt((x - d.x) * (x - d.x) + (y - d.y) * (y - d.y))
    local limit = radius or Data.HIDEOUT_PROXIMITY
    return {
        hideout = hideout,
        distance = dist,
        in_range = dist <= limit,
        anchor = { x = d.x, y = d.y },
    }
end

-- ---------------------------------------------------------------------------
-- Serialization
-- ---------------------------------------------------------------------------

function World.encode(world: any): string
    return Codec.encode(world)
end

function World.decode(text: string): (any?, string?)
    local ok, data, err = pcall(Codec.decode, text)
    if not ok then
        return nil, "decode failed: " .. tostring(data)
    end
    if data == nil then
        return nil, "decode failed: " .. tostring(err or "unknown")
    end
    if type(data) ~= "table" then
        return nil, "decoded value is not a table"
    end
    if data.schema_version ~= Data.SCHEMA_VERSION then
        return nil, string.format("unsupported schema_version %s", tostring(data.schema_version))
    end
    -- Keep generated ids ahead of everything already on disk. Older or edited
    -- saves can carry a low next_id; without this, the next record would reuse
    -- an existing id and overwrite that person's history.
    local next_id = tonumber(data.next_id) or 1
    local max_id = 0
    for _, id in ipairs(data.record_order or {}) do
        local digits = string.match(tostring(id), "^n(%d+)$")
        local n = if digits ~= nil then tonumber(digits) else nil
        if n ~= nil and n > max_id then
            max_id = n
        end
    end
    data.next_id = math.max(math.floor(next_id), max_id + 1, 1)
    data.people = data.people or {}
    data.people_order = data.people_order or {}
    local pmax = 0
    for _, pid in ipairs(data.people_order) do
        local digits = string.match(tostring(pid), "^p(%d+)$")
        local n = if digits ~= nil then tonumber(digits) else nil
        if n ~= nil and n > pmax then
            pmax = n
        end
    end
    data.people_next_id = math.max(math.floor(tonumber(data.people_next_id) or 1), pmax + 1, 1)
    if type(data.day) ~= "number" or data.day < 1 then
        data.day = 1
    end
    return data, nil
end

return World
