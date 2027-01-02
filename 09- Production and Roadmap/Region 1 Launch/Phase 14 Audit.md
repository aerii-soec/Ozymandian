# Phase 14 audit | Wastes release boundary

**Acceptance pending.** Start with [CODEX_REGION1.md](../../CODEX_REGION1.md), the [launch package](README.md) and [roadmap](Implementation.md). This audit records source work and packaging. The owner deferred all testing. No features have been signed off.

## R1-001 | Baseline

The starting revision was `26efb945b2af6bb3ad23b6b9eee83efe0c881674`. The playable project is [roblox-game](../../roblox-game/README.md). The root combat sample, `roblox/` M0 project and older archives are historical. Edit the canonical Luau sources and Rojo tree. The generated place is an output.

- `default.project.json` maps shared modules to ReplicatedStorage, server code to ServerScriptService and controllers to StarterPlayerScripts. Main starts world services before player data loads. Profiles use ProfileService, DataService and ProfileSchema. The v3 schema and store names are unchanged.
- The previous server opened content from the union of saved region flags, the unbuilt-region preview and the grid override. Saved shrines could lead straight to sealed terrain. Legacy encounter services and the grid operated separately from story arenas. Quest stages used legacy kills and the old court could grant Ozymandias credit.
- Reviewed the launch documents and reference set including both maps, equipment and talismans, cosmetic outfits, the two mob sheets and mobile layouts. The approved roster and progression take priority over incidental image labels. Terrain, equipment and visual production remain in their scheduled phases.

| Evidence | Baseline | Phase 14 |
| --- | --- | --- |
| Source, configuration and dependency inspection | Reviewed | Changes recorded below |
| Rojo packaging | Unrun | Built locally, commit `9781cab` |
| Pure Luau and simulation | Unrun | Unrun |
| Studio, saves, multiple clients, latency, input and devices | Unrun | Unrun |

No pass or failure counts are available. No live save access, deployment or publishing. From `roblox-game/` the build command is `rojo build default.project.json -o "build/Ozymandian Latest.rbxlx"`. Use `rojo serve default.project.json` to sync with a separate Studio project. The local build used a Rojo executable under the Windows temporary tools directory because Rojo was absent from PATH. The matching local download is `public/Ozymandian-Latest.rbxlx`. Other historical packages were left intact.

## R1-002 | Source changes awaiting verification

- `def35a5` adds [ReleaseContent](../../roblox-game/src/shared/Config/ReleaseContent.luau). It admits only `Region1_Desolation`, `khem_ra` in `GatesOfDustArena` and `ankh_vor` in `BoneDunesArena`. Progression, gates, grid, biome tracking, travel, spawn, co-op movement and map discovery share this boundary. Server movement corrects excursions to safe ground. Old checkpoints and lost essence outside the boundary have reachable fallback positions near the Threshold.
- The old Colossus, wardens, field bosses, court fog, throne, ending choices, NG+ and player invasions are disabled. Retained assets and old flags stay available for compatibility. A legacy kill no longer creates a new final-boss win. Existing historical flags are preserved and excluded from Wastes quest counts.
- `6c46fee` connects quest stages to either order of personal story wins. Khem-Ra grants Sand-Strider. Ankh-Vor records future eligibility without opening the canal. The petrified brothers supply replacement metal for Mika. Kaelen can offer his task late. The Maiden can recover the shard from Vael's pack after his death. Vael's hostile NPC encounter is distinct from player invasions.
- `554bfe1` adds [release.luau](../../roblox-game/tests/sim/release.luau) and updates [bosses.luau](../../roblox-game/tests/sim/bosses.luau). The scenarios cover mixed profiles, preview flags, exact boss IDs, old saves, region travel, late dialogue and the difference between eligibility and access.

## R1-003 | Documentation and workflow

The root and playable READMEs direct new work to the launch package. Older world, architecture, asset, dependency and testing proposals retain their context with supersession notices. The Phase 14 skill files and relevant references informed these changes.

| Repository skill | Application |
| --- | --- |
| `roblox-architecture` | Shared release policy, service boundaries and profile ownership |
| `roblox-luau` | Strict typed helpers, immutable policy and existing module conventions |
| `roblox-code-review` | Traced independent spawn, travel, progression and dialogue paths |
| `roblox-security` | Server-side restrictions, including checks after streaming yields |
| `roblox-testing` | Isolated simulation fixtures and explicit evidence boundaries |
| `roblox-tooling` | Rojo project mapping, local build and focused Git commits |

## Remaining gate

When testing is requested, run the following from `roblox-game/` with a standalone Luau CLI. Run original scenarios separately on the baseline revision for comparison. These commands have **not** been executed.

```powershell
python tests/run.py
$luau = (Get-Command luau).Source
foreach ($scenario in 'release','bosses','client','exploration','progression','narrative','openworld','scenario') {
    python tests/sim/run.py $luau "$scenario.luau"
}
```

- Review historical expectations for court combat, wardens, invasions, field bosses, region previews and endings. Preserve their earlier evidence and separate obsolete assertions from regressions in retained features.
- In Studio, check the two live bosses and zero extras with mixed saves and both preview flags. Verify all four borders, map, resting, co-op, spawn and essence recovery under streaming and latency. Check isolated save/rejoin and reward idempotency. Run the quest routes in both boss orders, including lost metal, a hostile or slain Vael and late introductions. Exercise PC, touch and gamepad with multiple clients.
- Resolve failures and review acceptance before R1-004, the Phase 15 account and slot migration. World construction and encounter isolation belong to Phase 18. The two-boss canal interaction and personal chapter completion belong to Phase 19. Reserve the game ending for the final boss.
