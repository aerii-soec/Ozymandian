# 2026-12-31: T-08 movement validation correction

Final, narrowly scoped correction strengthening server-side movement validation and measurable acceptance criteria for conditional fallback `T-08`. No Roblox scripts, game build, or implementation tests were created or completed, and no existing architecture design or confirmed decisions in [[Decision Log]] were changed.

## Corrections made
- **Strengthened `T-08` movement validation (`[[Task Breakdown]]`):** Added explicit movement-validation requirements covering permitted client movement inputs (`Direction2D`, discrete state intents, validated camera aim, provisional sequence-tagged position/velocity samples), server-validated state/position (`[[Combat]]`, `[[Stamina and Defence]]`, `[[Sand Tide and Hazards]]`), interval-bounded displacement (`Free`, `Sprint`, `Dodge` `0.6 s` / `about 12 studs`, restricted combat states, server-applied knockback and hazard relocations), acceleration/speed/vertical (`P13` no-jump) and impossible-change validation, swept obstacle/wall/gate collision checks, non-stuck authoritative correction/reconciliation, evaluation of melee reach (`6`/`8` studs), arcs (`100°`/`120°`), `120°` block facing and obstruction from server-validated positions, and latency/prediction tolerance at 100/200/300 ms without false-positive flagging.
- **Measurable `T-08` acceptance criteria (`[[Task Breakdown]]`):** Added a dedicated **Server-side movement validation and anti-manipulation** pass/fail criterion and aligned forged-request, moving-target/wall-obstruction, 100/200/300 ms four-player combat, and equivalent server-performance criteria so `T-08` explicitly verifies forged movement rejection, speed/teleport correction, intact legitimate move/sprint/dodge/knockback, no range/obstruction bypasses, no persistent desynchronization or stuck states, and equivalent server performance measurement against `T-01`–`T-07`.
- **M0 acceptance alignment (`[[Roadmap]]`):** Updated M0 acceptance bullets to include unauthorized displacement/movement manipulation and non-stuck/no-persistent-desync movement behavior while keeping `T-08` strictly conditional and keeping M1 gated on either `T-01`–`T-07` server authority or `T-08` conventional fallback.
- **Security consistency (`[[Networking and Security]]`):** Added a concise **Conventional fallback movement validation (conditional T-08)** subsection and aligned the `Threats` table and `Testing criteria` without modifying the preferred server-authority architecture.

## Movement thresholds derived vs. requiring M0 measurement/approval
- **Preserved existing vault values (unchanged):** Dodge `0.6 s` duration / `about 12 studs` total displacement / `20` stamina; Sprint `8/s` stamina in combat (`0/s` out of combat); `Soft sand −25%` move speed; `P13` no jump in slice; Sword `6 studs` / `100°` arc; Great maul `8 studs` / `120°` arc; Block `120°` front arc; `Pit` safe-ground recording interval `1 s`; `Collapsing crust` `1 s` crack.
- **Marked as M0 measurements requiring approval (not invented):** Base `Free` walk/run speed; `Sprint` speed/multiplier; restricted-state movement caps (`Attack`, `Block`, `Block Stun`, `Drink`, `Interact`, `Stagger`); instantaneous `Dodge` per-step velocity curve/peak displacement; server-applied knockback magnitudes/curves; horizontal acceleration, step-up/slope, vertical-drop, and teleport thresholds; swept collision query filter/capsule tolerances; attack-range/facing lag-tolerance bounds; and 100/200/300 ms latency jitter/credit buffers and correction-rate thresholds.

## Consistency verification
- Existing movement and combat values in `[[Combat]]`, `[[Stamina and Defence]]`, `[[Damage and Weapons]]`, and `[[Sand Tide and Hazards]]` were not modified.
- Confirmed decisions `C1`–`C7` (including the four core confirmed decisions `C1`–`C4`: 4 players, lock-on, free build, separate Ozymandian Expansion) remain intact in `[[Decision Log]]`.
- Task IDs `T-01`–`T-38` and dependency gates in `[[Dependencies]]` remain unbroken; `T-08` remains strictly conditional and M1 still requires either `T-01`–`T-07` or `T-08`.
- No unrelated files were rewritten.

## Changed files
- `09- Production and Roadmap/Task Breakdown.md`
- `09- Production and Roadmap/Roadmap.md`
- `07- Technical Architecture/Networking and Security.md`
- `11- Changelog/2026-12-31 T-08 Movement Validation Correction.md`
