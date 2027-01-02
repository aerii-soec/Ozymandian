# Player motion and weapon handling

Open **Ozymandian Motion.rbxlx** from build. The place includes the UI pass. The active Studio session was left alone.

## Controls

Normal attack uses primary click, RB or the touch attack button. Hold and release R, RT or the touch heavy button to charge. Q, R3 or LOCK turns toward the target. The server chooses a visible target in front of the character, so the mouse pointer is not an independent aim point. Rebuke after a parry remains a close counter. Weapon arts and the four skill slots stay separate.

| Family | Light chain and charged attack |
| --- | --- |
| Blade | Opposing slashes, vertical finish and diagonal heavy |
| Dagger | Short rising and falling cuts, close punctures |
| Spear | Thrust, haft sweep, extended thrust and long heavy |
| Great | Wide diagonal cuts, overhead finish, broad heavy |
| Axe | Hooked diagonals, crossing chop and steep heavy |
| Warhammer | Descending strike, side swing and driving overhead blows |
| Mace | Short alternating blows, wide finish and diagonal crush |
| Bow | Draw and loose arrows, up to 85 studs |
| Staff | Glass shards up to 76 studs, 85 charged |
| Catalyst | Ember casts up to 56 studs, 65 charged |

These are family patterns. Each weapon’s signature skill is still specific to that item. Base shots use the existing stamina costs. Magical arts and learned skills retain their existing mana rules. Basic shot damage starts at 76% of the shared motion value before family scaling. These are initial tuning choices.

## Animation and effects

The advanced animation, characters and animation, advanced combat VFX and networking skills informed the implementation. The player uses Roblox humanoid joints and welded weapon parts. No new mesh, uploaded animation ID or external asset is required. The default avatar animation supplies base locomotion. PlayerMotion adds measured gait, weight transfer, recovery and joint poses in ProceduralAnimator. AnimationController reads the predicted local combat clock and the server start time for remote moves. This replaces the layered generic sword tracks.

The release cue is the start of the active window for basics and the existing skill windup for casts. Bowstring beams pull to the nock and release the shaft. Staff and catalyst cores brighten during preparation. The server checks combat scope, obstruction and contact, then applies damage. A short-lived OzShot instance supplies direction, range, velocity, start time and encounter membership. The client draws a fletched arrow, faceted shard or forked ember, plus a short tapering trail. Beyond 105 studs the decorative pieces are omitted. Beyond 190 studs the flight is culled. Cancellation or impact removes the flight with its server instance. Very short flights can end before the visual replicates.

## Review deferred

No playtest, device measurements or automated tests were run for this pass. Review R6 and R15 grip alignment, transitions at low frame rates, moving and elevated targets, charge interruptions, reload after respawn, two-client timing, and the balance of magical basic shots. Existing death and respawn handling is unchanged.
