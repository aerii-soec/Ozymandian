# 2026-12-31: T-08 criteria and task reference correction

Focused consistency correction to `T-08` acceptance criteria and historical changelog task mappings. No Roblox scripts, game build, or test runs were completed, and no architecture, system design, or confirmed decisions in [[Decision Log]] were changed.

## Corrections made
- **`T-08` acceptance criteria (`[[Task Breakdown]]`):** Added explicit, measurable pass/fail criteria for conditional fallback `T-08` covering server-side validation (attack timing, cooldowns, range, facing, attack arcs), server-authoritative hit detection and damage, duplicate-damage prevention across simultaneous/replayed/repeated requests, forged-request and client-manipulation resistance, moving targets and wall obstruction, four-player combat at 100/200/300 ms simulated latency, lock-on/camera aim/animation behavior, and equivalent client FPS and server performance measurements against `T-01`–`T-07`. Preserved existing Proposed targets in [[Performance and Mobile]] and explicitly marked unestablished quantitative thresholds as requiring M0 measurement or approval.
- **M0 fallback acceptance scope (`[[Roadmap]]`):** Clarified that `T-08` passes only when the fallback satisfies every applicable M0 acceptance criterion (including security and performance) together with the `T-08` pass/fail criteria in [[Task Breakdown]], while rollback-specific criteria apply only to the server-authority path (`T-01`–`T-07`).
- **Historical task mappings (`[[2026-12-31 Architecture Validation]]`, `[[2026-12-31 Audit Follow-up]]`):** Corrected stated current task mappings for the HUD and remote-router tasks to `T-18` and `T-21` (replacing `T-17` and `T-20` from prior numbering) while leaving historical descriptions of what the original tasks represented unchanged.

## Consistency verification
- `T-08` remains strictly conditional; `M1` remains gated on passing either `T-01`–`T-07` (server authority) or `T-08` (conventional fallback).
- `Task Breakdown` retains unique IDs `T-01` through `T-38` with no duplicate IDs or incorrect current task mappings elsewhere in the vault.
- Confirmed decisions (`C1`–`C7`, including `C1`–`C4`) remain unchanged.
- `.obsidian/graph.json` remains at `"scale": 1`.
- No unrelated files were modified.

## Changed files
- `09- Production and Roadmap/Task Breakdown.md`
- `09- Production and Roadmap/Roadmap.md`
- `11- Changelog/2026-12-31 Architecture Validation.md`
- `11- Changelog/2026-12-31 Audit Follow-up.md`
- `11- Changelog/2026-12-31 T-08 Criteria and Task Reference Correction.md`
