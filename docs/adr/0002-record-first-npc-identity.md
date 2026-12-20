# ADR-0002: Records own NPC identity; peds are materialized for encounters

- Status: accepted (implemented; public MIT alpha released 2026-12-19 — the "POC" wording below is the original decision context)
- Date: 2026-12-19
- Deciders: project owner + agent

## Context

A Nemesis system must remember individuals across cell unloads, save/reload and game restarts. Entity/ped handles are runtime-only and do not survive those boundaries. The POC also wants organic crimes against ambient peds to be able to create a nemesis, not only pre-authored ones. Two tempting alternatives are wrong for v1: storing handles (breaks on reload) and re-finding the exact original ambient ped later (game population is not guaranteed to persist).

## Decision

Use a **record-first hybrid**:

1. `NemesisRecord` (with a stable generated id) is the durable entity; all identity, hate, relationships, scars and history live on it. Handles are never persisted.
2. A qualifying witnessed deed on an ambient ped creates a new record from the ped's look/model, district and a coarse fingerprint. The ambient ped itself is not taken over.
3. Encounters materialize the record: the adapter spawns a fresh ped from the stored look in the record's district, applies hostile relationship groups, drives approach/combat tasks, and reports the outcome back to the core. If spawning fails, the encounter aborts and the record is untouched.

## Consequences

- Positive: survives reloads and streaming deterministically; cleanly testable core; ambient crimes can create organic nemeses; spawning and outcome logic are decoupled.
- Negative: the returning nemesis is a newly spawned ped of the same look, not literally the exact original entity; adoption needs enough stored look data to be recognizable (model, district, name card reinforces identity); spawn points and mission safety must be engineered (Spike 0 P3/P5/P9).
- Rejected: spawn-only records (misses organic crimes); ambient-only records with exact entity re-binding (unreliable across reloads); persisting handles (fundamentally broken).

## Validation

Spike 0 P3–P5, P7 and P11. Slice 1/2 acceptance in `SCOPE.md` (A2–A6).
