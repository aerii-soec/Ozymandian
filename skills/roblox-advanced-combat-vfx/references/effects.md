# Effect recipes
Each recipe specifies geometry, sequence, contact and fallback. Times are artistic starting points, never damage timing.

| Effect | Construction and motion | Contact / low-quality fallback |
|---|---|---|
| Sword slash | Blade-tip and hilt attachments drive a tapered Trail; optional curved mesh with fading edge, aligned to actual swing plane | Directional spark fan at confirmed hit; low: trail + flash |
| Heavy hammer | Slow gathering dust, broad short arc, abrupt peak, delayed ground dust | Ground-normal ring and sparse ballistic chips; low: ring + dust |
| Spear thrust | Narrow forward streak, compressed tip glow, brief axial afterimage | Small forward burst; low: streak + spark |
| Dual blades | Alternating asymmetric trails, restrained overlap, stronger final accent | Per-hit confirmed sparks; low: one trail per active blade |
| Parry | Tight radial star and metal sparks at contact, fast decay | Distinct success cue only on confirmed parry; low: star |
| Arrow | Small head accent, narrow trail, orient along velocity | Surface-aligned impact; low: trail |
| Fireball | Bright compact core, irregular flame envelope, trailing embers | Expanding flame shell then smoke; low: core + burst |
| Homing orb | Core and curved trail following replicated/predicted path, no false collision | Reconcile at server impact; low: core + trail |
| Beam | Beam between attachments, narrow core and broader soft layer; endpoints follow authoritative range | Endpoint sparks; low: single Beam |
| Piercing shot | Continuous trail, separate per-target impact events | Do not terminate on first hit unless server says so |
| Ground slam | Telegraph footprint, downward motion, expanding ring, cracks aligned to surface | Debris and dust delayed after peak; low: boundary + ring |
| Lightning strike | Telegraph first, branching beam or mesh, single sharp pulse | Ground flash and short sparks; low: main bolt |
| Ice eruption | Ground frost, staggered angular shards rising, crystalline edge | Shards fade or sink; low: frost + main shard |
| Wind vortex | Rotating tapered ribbons, upward dust, readable center | Outward burst at end; low: one ribbon |
| Heal | Upward motes, gentle radial pulse, warm or green accent | Distinct from hostile zones; low: pulse |
| Shield | Curved shell or ring, subtle idle motion, localized hit ripple | Break fragments only on confirmed break; low: outline |
| Portal / summon | Expanding ring, inward particles, staged reveal | Fade rim after spawn; low: ring |
| Dash / teleport | Directional afterimage, departure and arrival accents | No misleading collision; low: short trail |
| Ultimate | Staged anticipation, unique signature, release, peak and controlled tail | Preserve telegraph and enemy silhouette; low: essential geometry |
| Boss transition | Distinct phase motif, environmental accents, controlled camera feedback | Cancel on encounter reset; low: core motif |
| Aura / enchantment | Sparse localized motes, slow cyclic motion, no constant glare | Stop on unequip/death; low: subtle outline or none for cosmetic |
| Status effect | Distinct shape and rhythm for burn, freeze, poison, stun | End on authoritative status removal; low: readable icon or accent |

## Projectile lifecycle
Spawn from actual muzzle attachment; use server timestamp and projectile ID. Interpolate visual position using authoritative trajectory or snapshots; orient to tangent, handle zero velocity, and reconcile without duplicate impacts. Do not raycast client visuals to award damage. Stop trails on termination and allow bounded tail decay. Handle timeout and streamed-out targets.

## Impact materials
Use raycast normal to orient rings and dust; choose metal sparks, stone chips, soil dust, wood splinters or water ripples from known material. Keep cosmetic debris noncollidable, nonqueryable and nontouchable. Never change terrain or gameplay collision for a cosmetic effect.
