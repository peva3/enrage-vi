--!strict
-- Reuse of GTA VI's existing ambient NPC voice acting for enRAGE VI interactions.
-- Pure Luau: builds the request buffer layout documented in VISE
-- docs/re-deep/ambient-speech-1.0.2.1.md; the runtime passes it to
-- AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE on the interacting ped.

local Speech = {}

Speech.REQUEST_SIZE = 0x48
Speech.PARAMS_HASH = 0xA7D938A5
Speech.VARIATION_ANY = 0xFFFFFFFF
Speech.FORCE_BASE = 0x4000

-- Default-level ambient contexts heard on a street ped in GTA VI 1.0.2.1
-- (VISE ambient-speech findings, 2026-12-07/08). The native refuses
-- non-default/high contexts; these are safe to try on any ambient voice.
Speech.CONTEXTS = {
    greet = 0x9C023ECA,
    greet_friendly = 0x9123729A,
    taunt = 0x7544FF0B,
    thanks = 0x697B520F,
    bye = 0x9AE2B3FC,
    insult = 0xA2BF3AD2,
    cheer = 0x8A9AE125,
}

-- enRAGE interaction -> context name (existing voice acting reused in context).
Speech.INTERACTIONS = {
    encounter_start = "taunt",
    assault_victim = "insult",
    insult = "insult",
    taunt = "taunt",
    interrogate = "taunt",
    spare_recruit = "thanks",
    recruit_spawn = "greet_friendly",
    companion_joined = "cheer",
    kindness = "thanks",
    peace = "thanks",
    threaten = "taunt",
    survivor = "taunt",
    player_died = "taunt",
    greet = "greet",
    thanks = "thanks",
    cheer = "cheer",
    bye = "bye",
}

function Speech.context_hash(name: string): number?
    return Speech.CONTEXTS[name]
end

-- Returns (context_hash, context_name, source) for an enRAGE speech kind.
-- source is "context" when the kind names a raw context, or "interaction"
-- when it is mapped through INTERACTIONS.
function Speech.context_for(kind: string): (number?, string?, string?)
    local direct = Speech.CONTEXTS[kind]
    if direct ~= nil then
        return direct, kind, "context"
    end
    local mapped = Speech.INTERACTIONS[kind]
    if mapped ~= nil then
        local hash = Speech.CONTEXTS[mapped]
        if hash ~= nil then
            return hash, mapped, "interaction"
        end
    end
    return nil, nil, nil
end

-- Builds the 0x48-byte request buffer used by PLAY_PED_AMBIENT_SPEECH_NATIVE.
-- Layout (offsets from VISE ambient-speech docs, scripts' template):
--   +0x10 u32 context hash        +0x14 u32 force id (non-zero, changes per call)
--   +0x18 u32 variation (-1 any)  +0x1C u32 params hash 0xA7D938A5
--   +0x20 u32 0                   +0x24 u32 4
--   +0x28 u32 2                   +0x2C..0x3B entity spoken to (zero = none)
--   +0x40 u32 2                   +0x44 u32 0x00010101
function Speech.build_request(context_hash: number, force_id: number?, variation: number?): buffer
    local b = buffer.create(Speech.REQUEST_SIZE)
    buffer.writeu32(b, 0x10, context_hash % 0x100000000)
    buffer.writeu32(b, 0x14, (force_id or 1) % 0x100000000)
    buffer.writeu32(b, 0x18, (variation or Speech.VARIATION_ANY) % 0x100000000)
    buffer.writeu32(b, 0x1C, Speech.PARAMS_HASH)
    buffer.writeu32(b, 0x20, 0)
    buffer.writeu32(b, 0x24, 4)
    buffer.writeu32(b, 0x28, 2)
    buffer.writeu32(b, 0x40, 2)
    buffer.writeu32(b, 0x44, 0x00010101)
    return b
end

-- Next non-zero force id distinct from the previous one. The native forces a
-- line when +0x14 is non-zero and differs from the line currently playing.
function Speech.next_force_id(counter: number): number
    local n = math.floor(counter) % 0x7FFF
    if n <= 0 then
        n = 1
    end
    return Speech.FORCE_BASE + n
end

-- Human-readable plan used by docs/tests: which existing voice context each
-- enRAGE interaction tries, and what subtitle/hint text accompanies it when
-- the voice bank has no matching line.
Speech.PLAN = {
    { interaction = "Ambush starts", context = "taunt", target = "nemesis ped" },
    { interaction = "Player assaults a ped", context = "insult", target = "victim ped" },
    { interaction = "Interrogation prompt pressed", context = "taunt", target = "nemesis ped" },
    { interaction = "Spare & recruit accepted", context = "thanks", target = "nemesis ped" },
    { interaction = "Recruit called as companion", context = "greet_friendly", target = "companion ped" },
    { interaction = "Kindness / peace payoff", context = "thanks", target = "nemesis ped" },
    { interaction = "Threatening telegram", context = "taunt", target = "nemesis ped" },
    { interaction = "Nemesis survives or escapes", context = "taunt", target = "nemesis ped" },
}

return Speech
