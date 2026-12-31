# Dependencies

M0 is the immediate gate. No M1 production feature may rely on the proposed server-authority path until T-01 through T-07 pass; any failed authority criterion must be resolved by the documented fallback gate in [[Roadmap]].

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
  T07 --> M1[M1 Four-player combat]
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
| [[Combat]] | M0 shared-state/rollback result, [[Roblox Architecture]] |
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
