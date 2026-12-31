# 2026-12-31: M0 roadmap correction

Focused correction to the M0 fallback path and gate. No Roblox scripts or game build were created, and all confirmed design decisions in [[Decision Log]] remain unchanged.

## Corrections made
- **Conditional fallback task (`[[Task Breakdown]]`):** Added `T-08: Conventional server-validated architecture fallback (conditional)` immediately after `T-07`, specifying its required server-validated prototype scope, repeated M0 tests, equivalent measurements, and strict activation rule. Renumbered M1–M6 tasks to `T-09` through `T-38` to avoid duplicate `T-08` IDs.
- **Fallback decision gate (`[[Roadmap]]`):** Separated M0 failures into Category A (architecture-related failures that may trigger `T-08`) and Category B (non-architecture failures requiring their own fixes without triggering fallback), and defined the 6-step decision process. Kept all M0 acceptance criteria intact.
- **Dependencies (`[[Dependencies]]`):** Added the `M0 validation gate` and conditional `T-08` branch to the Mermaid graph and prose so `M1` unambiguously requires either `T-01`–`T-07` (server authority) or `T-08` (conventional fallback).
- **Risk Register (`[[Risk Register]]`):** Revised `R1` (server-authority failure) and `R3` (camera aim transport limitations), added `R16` (conventional fallback failure) and `R17` (inconsistent architecture comparison conditions), aligned shifted task IDs (`T-09`–`T-38`), and ensured every risk lists an actionable mitigation and corresponding task.
- **Consistency (`[[Decision Log]]`):** Updated `U8` (`T-35`) and `U9` (`T-08 (conditional)`) to match the updated task numbering.
- **Obsidian setting (`.obsidian/graph.json`):** Restored `"scale": 1` (reverted the accidental viewport zoom change from `0.7132754626224416` in the previous revision); left all other `.obsidian` settings untouched.

## Changed files
- `09- Production and Roadmap/Task Breakdown.md`
- `09- Production and Roadmap/Roadmap.md`
- `09- Production and Roadmap/Dependencies.md`
- `09- Production and Roadmap/Risk Register.md`
- `01- Game Design/Decision Log.md`
- `.obsidian/graph.json`
- `11- Changelog/2026-12-31 M0 Roadmap Correction.md`
