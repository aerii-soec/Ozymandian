# Performance and Mobile

Status: all budgets are Proposed targets and Unverified until measured (U5).

## Purpose
Mobile-readable combat is a pillar.

## Player-facing behavior
Smooth on a mid-range phone, with large buttons and clear attack cues.

## Rules and mechanics
| Budget | Target |
|---|---|
| Client frame rate | At least 30 FPS on the reference phone, 4 players |
| Client memory | Under 1 GB |
| Server simulation | No sustained drop from full rate |
| Active enemy AI | 12 per server, 6 per fight |
| Network per client | Under 50 KB/s average |
| Draw calls | Under 500 |
| Join to control | Under 20 s |

### Touch layout
Left thumb moves. Right cluster: Attack (largest), Heavy, Dodge, Block; Lock and Flask above. Swipe the right side for camera and target switch. Safe areas respected; buttons at least 48 px; layout scale setting.

### Readability
Cues use shape, motion and sound; ground marks have outlines; limited particles from allies; HP and stamina near the top left; no information by color alone.

## Technical requirements
- Streaming with persistent models for enemies in active fights and landmarks.
- Modular environment kit with shared meshes.
- Animation tracks kept low per character.
- Pool effects; no per-frame searches of the whole world.

## Dependencies
[[Roblox Architecture]] · [[Lock-on]] · [[Asset List]]

## Edge cases
- Small screens and tablets use separate anchor layouts.
- Multitouch: move, block and camera at once.
- App backgrounded: treated as idle, then as disconnect.

## Failure conditions
Dropped inputs; overlapping buttons; cues invisible in bright dunes.

## Testing criteria
- Measure on a named reference phone each milestone.
- 10-minute four-player fight holds the targets.

## Open questions
- Which phone is the reference device?
