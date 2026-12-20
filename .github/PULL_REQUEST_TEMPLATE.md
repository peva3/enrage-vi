## Summary

What changed and why?

## Related issue

Closes #<!-- issue number, if any -->

## Type of change

- [ ] Bug fix
- [ ] New feature
- [ ] Safety guardrail / validator change
- [ ] Documentation / repository polish
- [ ] Refactor / test-only change

## Verification

- [ ] Offline tests pass: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\run-tests.ps1 -ViseSdkRoot "<path>"`
- [ ] Safety validator passes: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts\validate-safety.ps1`
- [ ] Strict Luau validation passes (if `mod/*.luau` or `mod/lib/*.luau` changed)
- [ ] Docs updated (`README.md`, `INSTALL.md`, `docs/architecture.md`, `docs/safety-guardrails.md`, `docs/manual-test-checklist.md`, `CHANGELOG.md` as relevant)
- [ ] No game files, `Vodka/`, saves, logs, `dist/`, secrets or third-party binaries added
- [ ] New game natives/VISE APIs (if any) are documented on the safety allowlist and covered by an offline test

## Live testing notes

If you tested in game, note your runner (VODKA/larp), VISE version, phone-kit version and which checklist items passed. Do not claim live verification you did not perform.
