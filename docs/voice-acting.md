# Voice Acting — Existing NPC Voice Reuse & Local Generation Scope

> Research + scope for giving enRAGE VI interactions real voice acting.
> Status: **existing-voice reuse implemented in the mod (offline-tested, in-game playback pending manual test); local generation is scoped here, not yet built.**
> Sources: VISE `docs/re-deep/ambient-speech-1.0.2.1.md` (in-game findings on GTA VI `1.0.2.1`, 2026-12-07/08), VISE `vise.d.luau`, local game file inventory.

## 1. What voice acting exists in the game for random NPCs

GTA VI gives ambient peds their own **ambient voice banks**, selected per ped by the game. You do not need to assign a voice to a random ped to use it — the ped already has one, and speech requests resolve against that voice's bank.

- **Identity:** a voice is identified by the whole joaat hash of its voice file name (for example a street voice `0466_a_f_y_civ_black_rural_mid_shouter_01` = `0x851AB458`; the two protagonists are `0x257E5BAC` and `0x2FE5AF54`). `AUDIO::GET_AMBIENT_VOICE_NAME_HASH` returns a runtime voice object pointer (not the hash) and reads 0 on the player until a voice is set.
- **Where the audio lives:** `audio.rpf` in the game folder (28.5 GB RPF9 archive on this install). Speech is stored as voice banks with Opus/XMA streams and `.zldbmt` subtitle resources per voice and language (one surveyed street voice had **417** subtitle rows; one protagonist voice had **15,200**). The radio/music extractors in our research do not extract speech banks, so the mod uses the game's own voice lookup at runtime instead of shipping or extracting clips.
- **Contexts (what a voice can say):** a line is `(voice, context, variation)`. The context hash is a hash of the line name without its number (`generic_greet_01/02/03` → greet has 3 variations on a street voice, greet_friendly 10 on a protagonist voice, thanks 2).
  Default-level contexts **heard in game on a street ped** (`1.0.2.1`, VISE findings):

| Context | Hash | Variations / notes |
| --- | --- | --- |
| `greet` | `0x9C023ECA` | 3 variations on the tested street voice |
| `greet_friendly` | `0x9123729A` | 10 variations on a protagonist voice |
| `taunt` | `0x7544FF0B` | hostile / mocking line |
| `thanks` | `0x697B520F` | 2 variations on a street voice |
| `bye` | `0x9AE2B3FC` | parting line |
| `insult` | `0xA2BF3AD2` | angry / insulting line |
| `cheer` | `0x8A9AE125` | celebratory line |

`curse` and `shocked` did **not** play on the tested street voice. Other default-level contexts very likely exist across the catalog, but only these are confirmed by VISE's in-game probes.

- **Playback path that works from a script:** `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` (`0xD72BDB9D71FB0122`, ABI `h,u64->b` — ped handle and pointer to a request struct). VISE's findings: the scripts' request template speaks and the game draws the line's own subtitle with speaker tag and text. A request with only the context set returns true and says nothing; a non-zero `+0x14` force id (different from the line playing) forces a line; variation at `+0x18` defaults to `-1` (pick any). The native refuses non-default / "high" contexts and conversation line ids.
- **Request layout (0x48 bytes, implemented in `mod/lib/evi_speech.luau`):**

| Offset | Field |
| --- | --- |
| `+0x00` | zero (u64) |
| `+0x08` | context-name pointer or 0 (use hash at `+0x10`) |
| `+0x10` | context hash (u32) |
| `+0x14` | force id: non-zero, different from the line playing (u32) |
| `+0x18` | variation: `0xFFFFFFFF` = any, `> 0` fixes it (u32) |
| `+0x1C` | params hash `0xA7D938A5` (u32) |
| `+0x20` | 0 (u32) |
| `+0x24` / `+0x28` | `4` / `2` as scripts pass them |
| `+0x2C..+0x3B` | entity spoken to (16 bytes, all zero = none) |
| `+0x40` / `+0x44` | `0x00000002` / `0x00010101` (the `0x0001010100000002` template qword) |

- **Other verified signal / utility natives:** `AUDIO::_GET_PLAYING_SPEECH_CONTEXT` (`h->u32`), `AUDIO::_GET_LAST_PLAYED_SPEECH_FOR_PED` (`h->u32`), `AUDIO::STOP_PED_SPEAKING`, `PED::GET_PLAYER_INTERACTION_TARGET_ENTITY`, `PED::GET_IS_PED_RESPONDING_TO_POSITIVE_INTERACTION` / `..._NEGATIVE_...`. Changing a ped's voice (`SET_AMBIENT_VOICE_NAME`) is present but unconfirmed; do not rely on it yet.
- **What the native does NOT give us:** non-default / high contexts (the engine submit path works only with memory writes to engine addresses, not exposed in VISE Luau), full scripted conversations, custom text-to-speech, or lip-sync for arbitrary audio. VISE's in-engine 3D custom speech pipeline (`audSpeechAudioEntity` / `xapu.dll`, Issue #278) is researched (static anchors only) and not live; viseme lip-sync for custom audio needs synthetic `RSC8` clip dictionaries.

## 2. What enRAGE VI now does with the existing voices

Added in `mod/lib/evi_speech.luau` + `mod/lib/evi_runtime.luau`:

- Every interaction that has a live ped plays an existing default-level ambient context on **that ped** via `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` and the 0x48-byte request buffer. Our hint box / overlay toasts / logs still carry the exact enRAGE text even when the voice bank has no line for that context.
- Mapping currently used (see `Speech.INTERACTIONS` / `Speech.PLAN`):

| enRAGE interaction | Reused context | Ped |
| --- | --- | --- |
| Ambush starts | `taunt` (`0x7544FF0B`) | spawned nemesis |
| Player assaults a ped (ambient adoption) | `insult` (`0xA2BF3AD2`) | victim |
| Interrogation prompt pressed / Interrogate action on a tracked or active ped | `taunt` | nemesis |
| `SPARE & RECRUIT` prompt pressed / Recruit action on active nemesis | `thanks` (`0x697B520F`) | nemesis (before cleanup) |
| Recruit called as companion | `greet_friendly` (`0x9123729A`) | companion ped |
| Kindness deed / payoff message | `thanks` | target ped if live |
| Threatening message | `taunt` | target ped if live |
| Peace message | `thanks` | target ped if live |
| Nemesis survives / escapes / player dies in an encounter | `taunt` (or `player_died`) | surviving nemesis before cleanup |

- VISE Menu adds **Toggle NPC voice reuse** (on by default); F8 debug line shows `Speech: on/off`; runtime logs `speech: <kind> -> <context>`.
- Each `_speak` uses a fresh non-zero force id (`0x4000 + counter`) so repeated interactions force a new line; variation stays `-1` (game picks any variation the voice has).
- Request building is pure and unit-tested (offsets, force id, variation, template qword); runtime calls are unit-tested with an injected `play_speech` hook. Live in-game playback is pending the manual test (native behaviour is documented as called/heard on 1.0.2.1 by VISE).

## 3. Gaps where existing voice acting is not enough

Ambient contexts are **short barks**, not conversational lines. They boost feel but cannot deliver:

- Full-sentence **interrogation answers** (leaders, stash, plans, grudge and need details).
- **Recruit oath / spare dialogue**, surrender lines, or a nemesis recognizing the player by history.
- **Death / last words**, street-memorial or local-news narration.
- Individual **named-character** voice identity for generated records (names, tempers, backstories are ours; the voice is whatever ambient bank the spawned model has).
- Negotiation lines for burner messages beyond what `taunt` / `thanks` imply.
- Non-default/high contexts refused by `PLAY_PED_AMBIENT_SPEECH_NATIVE`; scripted conversation playback is not a script-callable native path.

These are the gaps the local generation pipeline below is for.

## 4. Scoped local voice generation pipeline (not yet built)

**Goal:** fill the conversational gaps with locally generated speech that sounds like the character's existing voice, using only local models/scripts, while keeping ambient-context reuse as the zero-cost fallback.

**Deferred release check:** model and voice-provenance/licensing review stays deferred with the other pre-public-release checks.

### 4.1 Pipeline

1. **Corpus build (`tools/voice/build_corpus.py` — future):**
   - Source reference clips per ambient voice: either from a future speech-bank extractor (voice `.zldbmt` subtitle tables + Opus/XMA streams inside `audio.rpf`) or from short in-game captures of ambient lines.
   - Transcribe with a local ASR (e.g. faster-whisper) and align; store `voice_id`, `context`, `variation`, transcript, duration, language, sample rate.
   - Keep per-voice reference sets small and clean: target 5–30 s of speech per voice, mono 24 kHz+ WAV, trimmed/normalized.
2. **Voice profile selection (`voice/profiles/<voice_id>.json`):**
   - Map the generated ped model/voice hash and a temper/faction archetype (Hothead, Proud, Cold, Coward, Greedy, Loyal, Drifter) to one reference profile; no profile is required for ambient reuse.
3. **Line manifest (`voice/manifest.json`):**
   ```json
   {
     "schema": "evi.voice_lines.v1",
     "lines": [
       {
         "id": "interrogate.leader.ack.01",
         "interaction": "interrogate",
         "question": "leader",
         "voice_profile": "street_male_rough",
         "text": "The boss? He runs the docks out of Port Gellhorn.",
         "emotion": "wary",
         "priority": 10,
         "script": "tools/voice/generate_lines.py"
       }
     ]
   }
   ```
   Keys: `interaction`, optional `question`, `temper`, `faction_id`, `voice_profile`, `text`, `emotion`, `duration_target_s`, `priority`; missing clips fall back to ambient context + overlay text.
4. **Local generation script (`tools/voice/generate_lines.py` — future):**
   - Reads the manifest and selected voice profiles.
   - Synthesizes speech with a local TTS/voice-cloning engine (candidate classes: XTTS-v2 / F5-TTS / StyleTTS2 / Kokoro for base speech; Piper/Kokoro as fast offline fallback) and/or timbre-converts a neutral read with a local voice-conversion model (RVC/Applio-style) toward the reference clips.
   - Post-processes to game-friendly assets: mono 48 kHz (or Opus) WAV, loudness-normalized (e.g. EBU R128 −16 LUFS), trimmed silence, target 0.8–4 s per bark/answer, max 4 MiB for `vise.audio.play_at` Opus / 32 MiB WAV, output `voice/generated/<line_id>.opus` + `voice/generated/index.json`.
   - Deterministic seeds per line id; all processing offline; no cloud dependency.
5. **QA gate (`tools/voice/validate_voice_pack.py` — future):**
   - Manifest/schema validation, every `voice_profile` has references, every generated file decodes and meets duration/size/loudness limits.
   - ASR round-trip intelligibility check (transcribe generated audio; WER against target text).
   - Speaker similarity score between generated line and profile references (e.g. speechbrain ECAPA / Resemblyzer cosine, configurable threshold) — report measured, never assumed.
   - Coverage report: interactions with existing ambient-context coverage vs generated-line coverage vs text-only fallback.
6. **Runtime playback (future `mod/lib/evi_voice.luau` + `evi_runtime` integration):**
   - `_speak(ped, kind, context_key)` first looks up a generated clip for the current ped's voice profile / interaction / question; if found, calls `vise.audio.listener(camX, camY, camZ, heading)` every tick and `vise.audio.play_at(path, x, y, z + 0.6, { near = 2, far = 30, volume = 1 })`, with `vise.subtitle.show(text, duration_ms)` or our overlay/hint carrying the line text.
   - If no generated clip exists (or audio device unavailable / Linux), falls back to `AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE` with the existing context, then to text-only hint/toast.
   - Playback uses VISE's verified XAudio2 path (`.wav` / `.opus`, positional pan/distance); it does **not** go through the game's speech mixer or lip-sync visemes. In-engine speech/lip-sync integration remains a separate C++/RE track (VISE Issue #278 anchors) if we later need mouths to move.

### 4.2 Proposed layout

```
voice/
  profiles/<voice_id>.json       voice metadata + reference clip list
  profiles/<voice_id>/*.wav      reference clips (local, not committed unless chosen)
  manifest.json                  interactions -> lines/profiles/text
  generated/<line_id>.opus       generated clips + index.json (ignored or LFS by choice)
tools/voice/
  build_corpus.py
  generate_lines.py
  validate_voice_pack.py
mod/lib/evi_voice.luau           future custom-clip resolver/player
```

### 4.3 Phases and acceptance

| Phase | Deliverable | Acceptance |
| --- | --- | --- |
| V0 (done) | Ambient voice reuse (`evi_speech.luau`, runtime `_speak`, toggle, tests) | 31/31 offline tests pass; in-game voice/subtitle heard for at least ambush/interrogation/spare/kindness |
| V1 (scoped) | Corpus builder + 2–3 voice profiles from existing dialog | Profiles have 5–30 s clean refs, transcripts, normalized WAVs; reproducible script |
| V2 (scoped) | Generator for interrogation answers + spare/recruit lines | Generated `.opus` audio passes duration/loudness/ASR/similarity gates; manifest entry per line |
| V3 (scoped) | Runtime custom-clip playback + fallback chain | In-game positional playback works with `vise.audio.play_at`; missing clip falls back to ambient context/text; tests for resolver/fallback |
| Later (RE track) | In-engine speech slot / lip-sync visemes | Only if needed; requires C++/memory work beyond current VISE Luau API |

### 4.4 Open choices for the user

1. Preferred local model family and hardware budget (GPU VRAM) for voice cloning/conversion.
2. Which gap to fill first - recommended: interrogation answers (`leader/stash/plans/grudge/need`) and spare/recruit lines, since those are unique to enRAGE.
3. Whether generated clips belong in a separate voice-pack repo/source rather than the main mod repository (size + provenance).
4. Whether to keep ambient-context reuse as the default for barks and only generate the conversational gaps (recommended: yes).
