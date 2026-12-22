--!strict
-- Authored content and tuning for enRAGE VI. No game calls.

local Data = {}

Data.SCHEMA_VERSION = 3
Data.WORLD_SEED = 20261219
Data.MODEL_DEFAULT = "a_m_y_skater_01"
Data.MAX_RECORDS = 64
Data.MAX_AMBIENT = 16
-- Lightweight persistent people registry (strangers you have actually dealt
-- with). Kept separate from the 16-nemesis ambient record cap so the street can
-- remember faces without crowding out grudges.
Data.MAX_PEOPLE = 20
Data.PEOPLE_FORGET_DAYS = 4
Data.PEOPLE_KNOWN_MET = 3
Data.PERSON_STANDING_NEUTRAL = 40
Data.PERSON_STANDING_MIN = 0
Data.PERSON_STANDING_MAX = 100
Data.GREET_STANDING = 8
Data.ANTAGONIZE_STANDING = 18
Data.WITNESS_STANDING = 6
Data.HOSTILE_STANDING = 25
Data.FRIENDLY_STANDING = 60
-- Street presence / nameplate distances (metres).
Data.NAMEPLATE_STRANGER_DISTANCE = 22.0
Data.NAMEPLATE_KNOWN_DISTANCE = 45.0
Data.MEET_CARD_DISTANCE = 6.0
Data.INTERACT_DISTANCE = 4.5
Data.WITNESS_RADIUS = 26.0
Data.WITNESS_MAX = 4
Data.HIDEOUT_PROXIMITY = 45.0
Data.SIGNAL_MAX = 24
Data.SCAN_RADIUS = 30.0
Data.SCAN_MAX = 10
Data.MAX_CHRONICLE = 140
Data.MAX_DEEDS = 12
Data.MAX_SCARS = 6
Data.MAX_ARTICLES_PER_PAPER = 6
Data.MAX_NEWS_QUEUE = 64

-- Grudge tiers: hate >= threshold enters the tier.
Data.TIER_RESENTFUL = 25
Data.TIER_VENGEFUL = 50
Data.TIER_MURDEROUS = 75

Data.TIER_ORDER = { "calm", "resentful", "vengeful", "murderous" }
Data.TIERS = {
    calm = { id = "calm", name = "Calm", min = 0, max = 24, revenge = false },
    resentful = { id = "resentful", name = "Resentful", min = 25, max = 49, revenge = true },
    vengeful = { id = "vengeful", name = "Vengeful", min = 50, max = 74, revenge = true },
    murderous = { id = "murderous", name = "Murderous", min = 75, max = 100, revenge = true },
}

Data.TEMPERS = {
    {
        id = "Hothead",
        description = "Quick to anger, quick to swing.",
        negative_mult = 1.25,
        positive_mult = 0.75,
        cool_rate = 1,
        recruit_base = 8,
        revenge_bonus = 5,
    },
    {
        id = "Proud",
        description = "Will not let a slight go unanswered.",
        negative_mult = 1.15,
        positive_mult = 0.85,
        cool_rate = 1,
        recruit_base = 3,
        revenge_bonus = 4,
    },
    {
        id = "Cold",
        description = "Patient. Keeps a ledger and lets it cool slowly.",
        negative_mult = 0.95,
        positive_mult = 0.80,
        cool_rate = 0,
        recruit_base = 15,
        revenge_bonus = 2,
    },
    {
        id = "Coward",
        description = "Backs down from a fight, but not from a grudge.",
        negative_mult = 0.85,
        positive_mult = 1.00,
        cool_rate = 1,
        recruit_base = 45,
        revenge_bonus = -5,
    },
    {
        id = "Greedy",
        description = "Every slight has a price, and every pocket has a limit.",
        negative_mult = 1.10,
        positive_mult = 0.85,
        cool_rate = 1,
        recruit_base = 30,
        revenge_bonus = 1,
    },
    {
        id = "Loyal",
        description = "Slow to turn, slower to forgive those who hurt their own.",
        negative_mult = 0.90,
        positive_mult = 1.25,
        cool_rate = 1,
        recruit_base = 5,
        revenge_bonus = 3,
    },
    {
        id = "Drifter",
        description = "Comes and goes, remembers what sticks.",
        negative_mult = 1.00,
        positive_mult = 1.00,
        cool_rate = 1,
        recruit_base = 40,
        revenge_bonus = 0,
    },
}
Data.TEMPER_ORDER = { "Hothead", "Proud", "Cold", "Coward", "Greedy", "Loyal", "Drifter" }

Data.TRAITS = {
    { id = "gambler", label = "Gambler", description = "Can often be found at a card table." },
    { id = "traitor", label = "Traitor", description = "Would sell out a friend for the right price." },
    { id = "family_man", label = "Family Man", description = "Puts kin before the outfit." },
    { id = "drunk", label = "Drunk", description = "Liquid courage, unreliable hands." },
    { id = "devout", label = "Devout", description = "Never misses a service." },
    { id = "hot_blooded", label = "Hot-Blooded", description = "Escalates first and thinks later." },
    { id = "schemer", label = "Schemer", description = "Always working an angle." },
    { id = "veteran", label = "Veteran", description = "Has survived worse than you." },
    { id = "superstitious", label = "Superstitious", description = "Reads omens in everything." },
    { id = "jealous", label = "Jealous", description = "Keeps score of what others have." },
    { id = "chatty", label = "Chatty", description = "Talks too much when nervous." },
    { id = "stoic", label = "Stoic", description = "Barely flinches at anything." },
    { id = "greedy_streak", label = "Mercenary", description = "Loyalty lasts as long as the pay." },
    { id = "protective", label = "Protective", description = "Stands between trouble and his people." },
    { id = "reckless", label = "Reckless", description = "Acts before the odds are counted." },
    { id = "soft_hearted", label = "Soft-Hearted", description = "Remembers kindness longer than most." },
}

Data.QUIRKS = {
    "hums while walking",
    "never takes off a faded ball cap",
    "counts money twice",
    "whistles old radio tunes",
    "checks every exit on entering a room",
    "chews toothpicks",
    "keeps a lucky coin in one pocket",
    "walks with a slight limp in cold weather",
    "writes names in a pocket notebook",
    "polishes a watch that no longer runs",
    "taps three times before entering a door",
    "always sits facing the street",
}

Data.TRADES = {
    "dock worker",
    "taxi driver",
    "line cook",
    "bartender",
    "mechanic",
    "hotel porter",
    "fisherman",
    "pawn shop clerk",
    "valet driver",
    "security guard",
    "street vendor",
    "construction hand",
    "courier",
    "boat painter",
    "bouncer",
    "parking attendant",
    "tattoo artist",
    "delivery driver",
}

Data.FAITHS = { "none", "Catholic", "Baptist", "Methodist", "Santeria", "Evangelical", "atheist", "private about it" }

Data.FAMILY_TEMPLATES = {
    "has a sister in %s",
    "has a brother in %s",
    "has a wife in %s",
    "has a son in %s",
    "has a cousin in %s",
    "has a mother in %s",
}

Data.FIRST_NAMES = {
    "Marcus", "Dante", "Rico", "Malik", "Andre", "Hector", "Nico", "Tobias",
    "Elias", "Jonah", "Cedric", "Rafael", "Deshawn", "Luis", "Mateo", "Owen",
    "Mina", "Rosa", "Yara", "Nia", "Tessa", "Camille", "Alma", "Dahlia",
    "Ivy", "Naomi", "Selma", "Vera", "Greta", "Leona", "Sonia", "Jules",
}

Data.LAST_NAMES = {
    "Vale", "Mercer", "Rourke", "Solis", "Baptiste", "Cruz", "Devereaux", "Fontaine",
    "Hale", "Ibarra", "Kendrick", "Larkin", "Moreau", "Nash", "Okafor", "Pineda",
    "Quinones", "Reyes", "Stroud", "Toussaint", "Ulloa", "Vargas", "Whitlock", "Zamora",
}

Data.DISTRICTS = {
    { id = "vice_beach", name = "Vice Beach", paper = "Vice Beach Post", x = 1000.0, y = -1000.0 },
    { id = "downtown", name = "Downtown", paper = "Downtown Ledger", x = 150.0, y = 120.0 },
    { id = "little_haiti", name = "Little Haiti", paper = "Little Haiti Herald", x = -520.0, y = -260.0 },
    { id = "little_havana", name = "Little Havana", paper = "Little Havana Gazette", x = -800.0, y = 240.0 },
    { id = "port_gellhorn", name = "Port Gellhorn", paper = "Port Gellhorn Courier", x = -3000.0, y = -2000.0 },
    { id = "leonida_keys", name = "Leonida Keys", paper = "Keys Beacon", x = 2500.0, y = -3000.0 },
    { id = "grassrivers", name = "Grassrivers", paper = "Grassrivers Tribune", x = 1500.0, y = 3000.0 },
    { id = "ambrosia", name = "Ambrosia", paper = "Ambrosia Sentinel", x = -1500.0, y = 3000.0 },
}
Data.DISTRICT_BY_ID = {} :: { [string]: { id: string, name: string, paper: string, x: number, y: number } }
for _, d in ipairs(Data.DISTRICTS) do
    Data.DISTRICT_BY_ID[d.id] = d
end

Data.FACTIONS = {
    { id = "vice_beach_crew", name = "Vice Beach Crew", home = "vice_beach", motto = "Sun, sand, and owed favors." },
    { id = "little_haiti_syndicate", name = "Little Haiti Syndicate", home = "little_haiti", motto = "Quiet hands, long memories." },
    { id = "port_gellhorn_raiders", name = "Port Gellhorn Raiders", home = "port_gellhorn", motto = "What comes through the docks is ours." },
    { id = "sunset_cartel", name = "Sunset Cartel", home = "little_havana", motto = "Everything has a price." },
    { id = "bayfront_outfit", name = "Bayfront Outfit", home = "downtown", motto = "Suits in front, ledgers behind." },
    { id = "keys_smugglers", name = "Keys Smugglers", home = "leonida_keys", motto = "Out past the shallows." },
    { id = "grassrivers_hunters", name = "Grassrivers Hunters", home = "grassrivers", motto = "The swamp keeps secrets." },
    { id = "ambrosia_riders", name = "Ambrosia Riders", home = "ambrosia", motto = "No fences, no masters." },
}
Data.FACTION_BY_ID = {} :: { [string]: { id: string, name: string, home: string, motto: string } }
for _, f in ipairs(Data.FACTIONS) do
    Data.FACTION_BY_ID[f.id] = f
end

Data.RANKS = {
    [1] = { id = "leader", name = "Leader" },
    [2] = { id = "underboss", name = "Underboss" },
    [3] = { id = "captain", name = "Captain" },
    [4] = { id = "soldier", name = "Soldier" },
}
Data.RANK_TARGETS = { [1] = 1, [2] = 1, [3] = 1, [4] = 1 }

-- Pairs that start with blood between them (relation -100..100, <= -60 means war).
Data.INITIAL_FACTION_RELATIONS = {
    { "vice_beach_crew", "sunset_cartel", -70 },
    { "little_haiti_syndicate", "bayfront_outfit", -65 },
    { "port_gellhorn_raiders", "keys_smugglers", -55 },
    { "grassrivers_hunters", "ambrosia_riders", -30 },
    { "vice_beach_crew", "little_haiti_syndicate", 15 },
    { "sunset_cartel", "bayfront_outfit", 10 },
}

-- Deeds: hate delta before temper multipliers. Negative means kindness.
Data.DEED_ORDER = {
    "insult",
    "assault",
    "robbery",
    "vehicle_theft",
    "threaten",
    "killing",
    "kin_killed",
    "kindness",
    "peace_offer",
    "payoff",
}
Data.DEEDS = {
    insult = { kind = "insult", label = "Insulted", hate = 4 },
    assault = { kind = "assault", label = "Assaulted", hate = 10 },
    robbery = { kind = "robbery", label = "Robbed", hate = 12 },
    vehicle_theft = { kind = "vehicle_theft", label = "Stole from", hate = 6 },
    threaten = { kind = "threaten", label = "Threatened", hate = 8 },
    killing = { kind = "killing", label = "Killed", hate = 20 },
    kin_killed = { kind = "kin_killed", label = "Killed kin of", hate = 15 },
    kindness = { kind = "kindness", label = "Showed kindness to", hate = -3 },
    peace_offer = { kind = "peace_offer", label = "Made peace with", hate = -15 },
    payoff = { kind = "payoff", label = "Paid off", hate = -25 },
}

-- Backstory beats: { years_before_now, text_template with %s for a district name }.
Data.LIFE_EVENTS = {
    { 14, "left %s with nothing but a duffel bag" },
    { 12, "worked the docks and learned who really owns %s" },
    { 10, "did a stretch upstate and came back to %s" },
    { 9, "lost a brother to a deal gone wrong in %s" },
    { 8, "ran numbers for a bookmaker in %s" },
    { 7, "married, then buried the marriage in %s" },
    { 6, "drove a cab across %s and heard every secret in it" },
    { 5, "pulled one last job in %s" },
    { 4, "saw something in %s that was never reported" },
    { 3, "opened a failing business in %s" },
    { 2, "swore off the old crew after a bad night in %s" },
    { 1, "started keeping a list of people who owe him" },
}

Data.SCAR_NAMES = {
    "bullet scar across the ribs",
    "knife scar along the jaw",
    "badly healed arm",
    "limp from a shattered knee",
    "burn mark on one hand",
    "shallower voice after a throat wound",
}

Data.NEWSPAPER_FILLERS = {
    "Locals report a quiet night; the neon stays on.",
    "Harbor traffic is up and so are tempers at the docks.",
    "Weather: warm, humid, chance of trouble after dark.",
    "A reminder from the desk: if you see something, someone already knows.",
}

Data.INTERROGATION_QUESTIONS = {
    { id = "leader", text = "Where is your leader?" },
    { id = "stash", text = "Where is the stash?" },
    { id = "plans", text = "Who are you going after next?" },
    { id = "grudge", text = "Why do you hate me?" },
    { id = "need", text = "What do you want?" },
}

-- Per-person drives (enRAGE Minds: needs, stress, goals).
Data.NEEDS = {
    "money",
    "respect",
    "revenge",
    "a way out",
    "safety for the family",
    "a steady score",
    "the boss's chair",
    "one good night's sleep",
}
Data.GOALS = {
    "climb the ranks",
    "get out of the life",
    "settle an old score",
    "make enough to leave",
    "earn the crew's respect",
    "protect the family",
    "own a piece of the district",
    "outlive everyone who wronged him",
}
Data.MAX_STRESS = 100

-- Faction agendas drive daily economy/war behaviour (enRAGE Agenda/WorldSim).
Data.AGENDAS = {
    "expand",   -- pushes turf grabs, hideout seizures and skirmishes
    "money",    -- grows cash and product
    "revenge",  -- keeps crew wars hot and strikes more often
    "hold",     -- digs in: grows hideout stock and avoids drift
}
Data.MAX_MEMORIALS = 30
Data.SQUAD_ALLY_BY_TIER = { calm = 0, resentful = 0, vengeful = 1, murderous = 2 }

-- Encounter Flow 2.0: standoff beats, nerve/morale, location flavor and
-- aftermath loot. All pure tuning; runtime supplies timers and hooks.
Data.ENCOUNTER_VARIANTS = {
    { id = "street", label = "street", text = "%s catches up with you on the street." },
    { id = "alley", label = "alley", text = "%s corners you in an alley." },
    { id = "parking_lot", label = "parking lot", text = "%s is waiting by your car in a parking lot." },
    { id = "diner", label = "diner", text = "%s finds you outside a diner." },
    { id = "waterfront", label = "waterfront", text = "%s tracks you down by the waterfront." },
    { id = "motel", label = "motel", text = "%s blocks the walkway outside a motel." },
}
Data.NERVE_TEMPER = { Hothead = 20, Proud = 12, Cold = 8, Greedy = -6, Loyal = 6, Drifter = 0, Coward = -28 }
Data.NERVE_HOLD = 65
Data.NERVE_BREAK = 35
Data.ENCOUNTER_LOOT_CASH_BY_RANK = { [1] = 90, [2] = 60, [3] = 40, [4] = 25 }
Data.ENCOUNTER_LOOT_PRODUCT_BY_RANK = { [1] = 4, [2] = 3, [3] = 2, [4] = 1 }
Data.ENCOUNTER_STANDOFF_SECONDS = 6.0

-- Crew hideouts per faction home district (operations / turf seizures).
Data.HIDEOUT_NAMES = {
    vice_beach = "The Ocean Drive Boat House",
    downtown = "The Bayfront Counting House",
    little_haiti = "The Haitian Social Club",
    little_havana = "The Calle Ocho Cigar Room",
    port_gellhorn = "The Gellhorn Wharf Shed",
    leonida_keys = "The Low Tide Bait Shack",
    grassrivers = "The Grassrivers Airboat Hangar",
    ambrosia = "The Ambrosia Truck Stop",
}

Data.HIDEOUT_LOOT_PRODUCT_CAP = 25
Data.HIDEOUT_LOOT_CASH_CAP = 150
Data.HIDEOUT_LOOT_FRACTION = 0.5

Data.WOUND_PARTS = {
    "right shoulder",
    "left arm",
    "ribs",
    "right thigh",
    "left hand",
    "jaw",
    "gut",
    "left knee",
}
Data.WOUND_KINDS = { "bullet wound", "blade cut", "blunt trauma" }
Data.WOUND_SEVERITIES = { "graze", "deep", "critical" }
Data.MAX_WOUNDS = 8

Data.ROUTINE_SPOTS = {
    "the docks",
    "a corner bar",
    "the card room",
    "the morning market",
    "a motel on the strip",
    "the bus depot",
    "a barbershop",
    "the marina",
    "a pawn shop",
    "the back of a diner",
    "a parking garage off the avenue",
    "the steps of a shutdown hotel",
}
Data.ROUTINE_ACTS = {
    "watching the door",
    "drinking alone",
    "meeting a contact",
    "collecting a debt",
    "laying low",
    "holding court",
    "waiting on a phone call",
    "counting the night's take",
}
Data.ROUTINE_PERIODS = { "morning", "afternoon", "night" }

Data.MESSAGE_ACTIONS = { "peace", "threaten", "payoff" }

function Data.temper(id: string?)
    if id ~= nil and Data.TEMPERS ~= nil then
        for _, t in ipairs(Data.TEMPERS) do
            if t.id == id then
                return t
            end
        end
    end
    return Data.TEMPERS[7]
end

function Data.faction(id: string?)
    if id ~= nil and id ~= "" then
        local f = Data.FACTION_BY_ID[id]
        if f ~= nil then
            return f
        end
    end
    return Data.FACTIONS[1]
end

function Data.rank_name(rank: number): string
    local r = Data.RANKS[rank] or Data.RANKS[4]
    return r.name
end

function Data.district(id: string?)
    if id ~= nil and id ~= "" then
        local d = Data.DISTRICT_BY_ID[id]
        if d ~= nil then
            return d
        end
    end
    return Data.DISTRICTS[1]
end

function Data.nearest_district(x: number, y: number): string
    local best_id = Data.DISTRICTS[1].id
    local best_d = math.huge
    for _, d in ipairs(Data.DISTRICTS) do
        local dx = x - d.x
        local dy = y - d.y
        local dist = dx * dx + dy * dy
        if dist < best_d then
            best_d = dist
            best_id = d.id
        end
    end
    return best_id
end

function Data.tier_for_hate(hate: number): string
    if hate >= Data.TIER_MURDEROUS then
        return "murderous"
    elseif hate >= Data.TIER_VENGEFUL then
        return "vengeful"
    elseif hate >= Data.TIER_RESENTFUL then
        return "resentful"
    end
    return "calm"
end

function Data.tier_index(hate: number): number
    local id = Data.tier_for_hate(hate)
    for i, t in ipairs(Data.TIER_ORDER) do
        if t == id then
            return i
        end
    end
    return 1
end

function Data.tier_name(tier_id: string): string
    local t = Data.TIERS[tier_id]
    return if t ~= nil then t.name else "Calm"
end

function Data.deed(kind: string)
    return Data.DEEDS[kind]
end

function Data.district_faction(district_id: string): string
    for _, f in ipairs(Data.FACTIONS) do
        if f.home == district_id then
            return f.id
        end
    end
    return Data.FACTIONS[1].id
end

function Data.hideout_name(district_id: string, faction_name: string): string
    local named = Data.HIDEOUT_NAMES[district_id]
    if named ~= nil then
        return named
    end
    return faction_name .. " compound"
end

return Data
