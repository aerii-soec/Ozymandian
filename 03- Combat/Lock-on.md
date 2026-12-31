# Lock-on

Status: lock-on is Confirmed (C2); rules Proposed; numbers provisional. Selection is client-side. The server receives validated aim/facing input for combat and does not trust a selected target ID.

## Purpose
Keep combat readable with limited controls, especially on touch.

## Player-facing behavior
Press Lock: a marker appears on an enemy, the camera frames you both and you strafe around it. Flick to switch. Unlocked play still works.

## Rules and mechanics
- **Acquire:** living enemy within 60 studs, within 35° of screen center, with line of sight.
- **Priority:** lowest score of `0.6 × angle/35 + 0.4 × distance/60`; subtract 0.2 for a boss. No candidate: recenter the camera.
- **Switch:** flick right stick, flick mouse, or swipe the right side of the screen; picks the next target in that screen direction. 0.25 s cooldown.
- **Break:** beyond 75 studs, or no line of sight for 2 s, or Lock pressed again.
- **Death:** after 0.2 s, retarget within 30 studs and 60°; otherwise unlock.
- **Targets:** enemies only, never players.
- **Camera:** behind and above the shoulder, target kept on screen, pitch limited, pulled in when something blocks the view. It never snaps faster than a smooth 0.2 s turn.

### Target and combat interaction
- Selection and target switching run on the client. The server does not need to approve every local target choice; it independently validates the aim/facing and attack geometry.
- Keep the selected target through an attack unless it dies, becomes invalid/unavailable, or the player explicitly switches. Attack geometry uses the accepted facing/aim at attack start and the authored attack arc; camera movement alone cannot widen that arc mid-swing.
- During dodge, preserve the lock marker if the target remains valid. Dodge movement follows the movement input/control rule; the lock-on camera may track the target without forcing the character to face it throughout the dodge. Confirm this feel in M0.
- On target death/removal, invalidate immediately and run the existing retarget rule. Clear targets that leave eligibility, exceed break range or lose line of sight for the specified time.
- A target model streamed out on one client is locally unavailable, not necessarily dead. Clear/pause the local marker and reacquire when an eligible model is present; never infer server enemy death or reward eligibility from streaming.
- On a large boss, use a server-authored chest/upper-body aim point for the view score where available. One large model may expose multiple local camera aim points, but it remains one enemy and one authoritative entity.

### Camera-to-simulation input
Raw movement `Direction2D` describes stick/key intent and is not camera aim. `ViewportPosition` describes a pointer pixel and is not a world direction. The client turns the active aim pixel into a ray using the current camera, then normalizes that ray direction as a candidate world-space aim sample. A center-screen camera uses the viewport center; a touch-pointer scheme uses the active on-screen pointer position.

`Direction3D` is only a candidate transport: its documented behavior is a composite direction from assigned directional bindings, not an automatic camera `LookVector`. M0 must prove that a camera-derived value reaches the server for the correct simulation frame and replays correctly. If it cannot, use the explicitly validated aim-input transport documented in [[Networking and Security]] and record that it is outside assumed rollback support. Server validation checks finite/nonzero direction, sample freshness, permitted angular change, character state and facing; attacks still use their server-defined arc.

### Mobile and streaming
- Touch movement and camera-look zones must not compete for the same gesture. Lock/switch remains usable while moving and dodging.
- If a player is aiming by screen center, touch camera drags change camera orientation and the next center ray becomes the aim sample. If the player uses a pointer position, use the pointer `ViewportPosition` to build the ray.
- Do not mark every enemy model Persistent solely for lock-on. Check streamed availability, use local candidates only, and keep lock selection resilient to model arrival/removal. If one enemy must remain rendered within a bounded active encounter, test the appropriate streaming mode and its memory cost.

## Technical requirements
- Client controls camera, target choice, marker and switch cooldown.
- Server uses only validated aim/facing input and authoritative player/enemy state; it does not trust client target ID, distance, line-of-sight result or hit.
- Custom camera replaces default right-drag rotation while locked. Camera collision, target point and smoothing stay presentation-only.
- Remote and replicated player actions may arrive at different times. Telegraphs and attacks remain server-owned; a local lock does not guarantee that a remote player sees the same target.

## Dependencies
[[Combat]] · [[Networking and Security]] · [[Performance and Mobile]] · [[Roblox Architecture]]

## Edge cases
- Several players lock the same enemy: allowed and independent.
- Target downed-ally overlap: the Interact button revives; lock is unaffected.
- You are downed or die: unlock.
- Target kneeling: stays locked.
- Boss larger than the screen: aim at a chest point, allow camera distance to grow.
- Target streams out or is removed: local streaming loss clears local availability; actual server death/removal invalidates the entity for everyone.
- Spectating a teammate does not carry their lock.

## Failure conditions
Camera inside walls; lock flickering between two targets; a lock on something unreachable/dead; server accepts an aim jump that expands an attack arc; or streaming loss is mistaken for death.

## Testing criteria
- With 6 enemies on screen, the one nearest center is chosen.
- Switching never selects a dead or hidden local candidate; server still rejects invalid target geometry.
- M0 T-04 verifies acquisition/switching while moving and dodging, camera aim conversion, accepted facing, boss point, streaming loss and return.
- A phone tester can hold lock while moving and dodging; the touch layout does not swallow attack or dodge input.
- No camera clipping in the dungeon's narrowest corridor.
