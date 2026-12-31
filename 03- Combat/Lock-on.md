# Lock-on

Status: lock-on is Confirmed (C2); rules Proposed; numbers provisional.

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

## Technical requirements
- Selection runs on the client; the server needs only facing and camera direction.
- Send both as direction input actions (Unverified: U3). The server treats them as ordinary aim and never trusts a client's claim of a hit.
- Enemy models must stay loaded while targetable despite streaming.
- Custom camera that replaces default right-drag rotation while locked.

## Dependencies
[[Combat]] · [[Networking and Security]] · [[Performance and Mobile]]

## Edge cases
- Several players lock the same enemy: allowed and independent.
- Target downed-ally overlap: the Interact button revives; lock is unaffected.
- You are downed or die: unlock.
- Target kneeling: stays locked.
- Boss larger than the screen: aim at a chest point, allow camera distance to grow.
- Target streams out or is removed: treat as death.
- Spectating a teammate does not carry their lock.

## Failure conditions
Camera inside walls; lock flickering between two targets; a lock on something unreachable or dead.

## Testing criteria
- With 6 enemies on screen, the one nearest center is chosen.
- Switching never selects a dead or hidden enemy.
- A phone tester can hold lock while moving and dodging.
- No camera clipping in the dungeon's narrowest corridor.

## Open questions
- Should lock engage automatically for touch players? Proposed: optional setting, off.
- Multiple lock points on large bosses?
