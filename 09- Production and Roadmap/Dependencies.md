# Dependencies

```mermaid
graph TD
  SA[Server authority spikes M0] --> C[Combat state and stamina M1]
  C --> H[Damage and hit detection M1]
  SA --> L[Lock-on M1]
  H --> E[Sweeper and Fracture M1]
  L --> E
  E --> CO[Aggro, scaling, revive M1]
  CO --> P[Persistence M2]
  P --> PR[Renown, levels, death M2]
  PR --> B[Surveyor M3]
  P --> S[Sessions M4]
  B --> W[Region, dungeon, tide M5]
  S --> W
  W --> REL[Polish and playtest M6]
```

| System | Needs |
|---|---|
| [[Combat]] | [[Roblox Architecture]] |
| [[Lock-on]] | Input actions, camera |
| [[Fracture]] | [[Damage and Weapons]] |
| [[Aggro and Scaling]] | [[Enemies]] |
| [[Death and Recovery]] | [[Data Persistence]] |
| [[Renown and Equipment]] | [[Data Persistence]], [[Shade Obelisks and Dungeons]] |
| [[The Surveyor]] | [[Fracture]], [[Co-op Play and Rewards]] |
| [[Sessions]] | [[Data Persistence]] |
| [[Sand Tide and Hazards]] | [[Shade Obelisks and Dungeons]] |

Task order is in [[Task Breakdown]].
