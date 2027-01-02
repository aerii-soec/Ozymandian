# Codex handoff — Ozymandian Region 1

Read [Region 1 launch specification](09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md), then [Implementation roadmap](09-%20Production%20and%20Roadmap/Region%201%20Launch/Implementation.md) and [World map](09-%20Production%20and%20Roadmap/Region%201%20Launch/World.md). These are the latest owner-approved scope, superseding older M0/vertical-slice plans where conflicting. Canonical game source is roblox-game/.

## Mandatory design supplements
- [Equipment and skills](09-%20Production%20and%20Roadmap/Region%201%20Launch/Equipment%20Catalog%20and%20Weapon%20Skills.md): exactly 4 skills per weapon (3 family + unique signature), 20 proposed weapons, full visible equipment except Talisman.
- [Premium avatars](09-%20Production%20and%20Roadmap/Region%201%20Launch/Premium%20Avatars%20and%20Visual%20Equipment.md): paid cosmetics only, no gameplay differences.
- [Mobile/cross-platform](09-%20Production%20and%20Roadmap/Region%201%20Launch/Mobile%20and%20Cross%20Platform%20UX.md): release-critical UX and device tests.
- [Grouped visual sheets](09-%20Production%20and%20Roadmap/Region%201%20Launch/Visual%20Reference%20Index.md): equipment, cosmetics and all 20 mobs. Use as design reference only.
Before every phase, read and apply the relevant existing repo skills listed in Implementation.md (skills/<name>/SKILL.md). Report which ones were used. This is planning only, not authorization to publish, create payment products or skip earlier gates.

## Current task — Phase 18R world rebuild
Read [Phase 18R reconstruction brief and maps](09-%20Production%20and%20Roadmap/Region%201%20Launch/World%20Rebuild/README.md). Start with 18R-A baseline, then complete B–F in small reviewable slices. Source anchors/IDs and gameplay scope override artistic concept. Retain multiplayer/party/private boss features, all earlier phases, save compatibility, mobile support and release gates. No publication or merge. The previous initial Phase 14 prompt below is historical.

## Historical first task prompt
Implement Phase 14 (R1-001 through R1-003) only. Study actual current project source, skills, test scripts and Rojo config. Audit and test existing code; report baseline results and unrun checks. Implement Region 1 release allowlist so Regions 2–5, extra legacy boss encounters and unfinished endings cannot be accessed in production; preserve code, assets and player saves. Add focused tests for exact two story boss IDs and region gates, including old unlocked profiles and development flag bypass. Keep all current working gameplay. Do not build new classes, mobs or world geometry yet. Do not publish or merge changes unless I explicitly ask. Use small reviewable commits and report changed files, test commands/results, unresolved risks and recommended next ticket. After Phase 14 is reviewed, proceed to Phase 15 in the same fashion.
