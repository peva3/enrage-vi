# ADR-0001: Start on VISE + Luau, keep a C++ VISE escape hatch

- Status: accepted (implemented on VISE v0.9.1 + Luau; public MIT alpha released 2026-12-19 — the "private POC" wording below is the original decision context)
- Date: 2026-12-19
- Deciders: project owner + agent

## Context

We are building a private proof-of-concept Nemesis-style mod for GTA VI story mode on the Xbox Series `1.0.2.1` build running under VODKA v0.8.1 on Windows. The mod is state-heavy (records, scores, relations, encounter director) with modest per-tick work if throttled, needs per-save persistence, overlay UI and reliable native calls for peds, relationships, tasks and damage. Research [outside this repository] identified the supported frameworks: VISE (MIT, C11/C++20 ABI + Luau, 6,829 live-verified natives, save blobs, UI kit, hot reload, Mod Test Kit, verified on VODKA) and ViceHook (MIT, C++ `.asi` + Lua 5.4, ScriptHookV-style, Kerosene ecosystem). VIper (Rust) and VINet (.NET, early alpha) are alternatives.

## Decision

Start with **VISE + Luau** on VODKA. Keep pure domain logic in a module layer free of native calls so it can be unit-tested offline and, if needed, the performance-sensitive adapter paths can move to a VISE C++20 plugin later without changing the rules.

## Consequences

- Positive: no compiler needed for the first slices; fast hot-reload iteration; direct access to all natives; built-in save blobs, UI and test kit; MIT licence is permissive for a private POC.
- Negative: Luau tick performance for heavier simulations is unproven; VISE API evolves quickly, so pin the tested version; overlay UI is less flexible than native menus; VISE uses the `xinput1_4.dll` proxy slot, which constrains some other frameworks (VIper has a fallback; not a concern for standalone first).
- Rejected: ViceHook C++ first (more setup and compile cycle before learning the game's behaviour; kept as alternative); VIper (Rust preference not established; smaller ecosystem); VINet .NET (too early, untested on VODKA).

## Validation

Spike 0 (`docs/native-spike-plan.md`) must pass P0–P10 within the performance budget. If it fails on a core capability, this ADR is superseded by a stack decision based on the fallback.
