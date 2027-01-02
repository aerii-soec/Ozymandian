# Dependencies

> **Historical scope.** Start with [CODEX_REGION1.md](../CODEX_REGION1.md). The [Region 1 launch package](../09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md) supersedes conflicting proposals and milestone order here. Earlier validation evidence and unresolved risks remain relevant.

M0 is the immediate gate. `T-08` is a conditional fallback task, not part of the default production path. **M1 cannot begin without one validated architecture**, satisfied by **either**:
- Successful completion of `T-01` through `T-07` using the server-authority path; **or**
- Activation (after an unresolved architecture-related failure in `T-01`–`T-07`) and successful completion of `T-08` using the conventional server-validated fallback, selected through the M0 fallback gate in [[Roadmap]].

```mermaid
graph TD
  T01[T-01 Authority foundation] --> T02[T-02 Combat simulation]
  T01 --> T03[T-03 Melee hit detection]
  T02 --> T03
  T01 --> T04[T-04 Lock-on and camera]
  T02 --> T05[T-05 Animation synchronization]
  T03 --> T06[T-06 Four-player encounter]
  T04 --> T06
  T05 --> T06
  T06 --> T07[T-07 Stress and mobile]
  T07 --> M0Gate{M0 validation gate}
  M0Gate -->|Pass: server authority T-01..T-07| M1[M1 Four-player combat]
  M0Gate -.->|Unresolved architecture failure after correction| T08[T-08 Conventional fallback - conditional]
  T08 -->|Pass: fallback selected under equivalent test conditions| M1
  M1 --> P[Persistence and progression M2]
  P --> PR[Renown, levels, death M2]
  PR --> B[Surveyor M3]
  P --> S[Sessions M4]
  B --> W[Region, dungeon, tide M5]
  S --> W
  W --> REL[Polish and playtest M6]
```

| System | Needs |
|---|---|
| [[Combat]] | Validated M0 architecture (`T-01`–`T-07` server authority or `T-08` conventional fallback), [[Roblox Architecture]] |
| [[Lock-on]] | M0 input/camera conversion, client camera and server aim validation |
| [[Damage and Weapons]] | M0 moving-target, wall, duplicate-hit and simultaneous-attack result |
| [[Fracture]] | [[Damage and Weapons]], server-confirmed hit path |
| [[Aggro and Scaling]] | [[Enemies]], server-owned enemy/telegraph path from M0 |
| [[Death and Recovery]] | [[Data Persistence]] |
| [[Renown and Equipment]] | [[Data Persistence]], [[Shade Obelisks and Dungeons]] |
| [[The Surveyor]] | [[Fracture]], [[Co-op Play and Rewards]] |
| [[Sessions]] | [[Data Persistence]], four-player encounter contract |
| [[Sand Tide and Hazards]] | [[Shade Obelisks and Dungeons]] |

Task order and gates are in [[Task Breakdown]] and [[Roadmap]].
