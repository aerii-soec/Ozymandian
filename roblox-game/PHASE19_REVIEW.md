# Chapter I • review handoff

Testing paused at the owner's request during 19K. All Studio steps below are **NOT RUN**. Use an isolated test copy with disposable profiles when testing resumes. Use [Ozymandian R15](build/Ozymandian%20R15.rbxlx) for this revision. Ozymandian Latest was locked in Studio and still contains the previous cast. Open the place locally and use Play to generate the world. Keep production profiles separate.

## How the chapter works

A new slot bears the Journey19 flag. Its opening runs 82 seconds. The first six shots show the oath and the burial of the capital. The last three return to the selected character. The tomb opens north toward camp. A side aisle holds a censored name. The last seal points toward the first rest. Existing slots bypass both stages, including old v4 characters whose unused intro bit was false. A new unfinished opening can start over after an interruption. It has a server timeout of 87 seconds. Clients acknowledge a specific scene token.

At camp, the Traveller's erased maps and the Maiden's fever ledger tell different stories about the same carts. Mika's family weakened the chains, Kaelen left the watch to rescue families and Vael wants to correct the ritual. Ask each witness about their loss. Find the associated evidence and return it for 900 Essence once. Other matters opens the prior four quest trees. Existing hostility and absence rules still apply. Evidence and journal entries are optional. Eight pairs of records can be found in either order. Explore the fortress from either approach or follow the ribs west first.

Each introductory and phase scene uses its own Seen flag. A new viewer in the locked group selects full playback. Returning groups get 2.5 seconds with a three-second server deadline. Skipping closes the local presentation. The server keeps participants anchored and combat blocked until the last acknowledgement, departure or timeout. Defeats can be skipped while the server completes the existing dissolve and reward path. Only personal victories count. After both victories ring the lock bell at X -450, Z -9. The Maiden projects the Gardens locally. The border stays sealed. ChapterCompleted changes the bell, journal and conversations. No forced reset.

## Opening storyboard review

The nine panels supplied by the owner guide the framing and timing. Shot labels and timecodes are review notes. Only narration and the awakening title appear in the film. The client builds one temporary 3D set at a time. The timing data is in [Films](src/shared/Data/Films.luau) and the [director](src/client/Controllers/Opening/Director.luau) coordinates scenery, actors, lighting and transitions.

All checks below are **NOT RUN**. Use an unused slot in an isolated copy. Keep existing characters intact.

The opening has no sound cues. Confirm that menu and weather sounds stop, that no sound plays during the last transition and that normal game audio returns after both skip and completion. Future narration can use the line timings in Films. The sound controller suppresses pooled game effects until the director releases the scene.

Check that the player Humanoid uses R15 on creation, respawn and rejoin. Check the awakening and both starting and stopping in a walk, sprint, dodge and attack. Watch the knees on steps and the hands while weapons are drawn and stowed. Verify the waist, wrists and elbows return to neutral without snapping.

During the balcony and oath shots, inspect Ozymandias under Workspace → Memory. Confirm the R15 Humanoid, fifteen body parts, anchored root, waist, elbows, wrists, knees and ankles. Check the mask and crown during the head turn, armor during the arm lift and mantle during the bow. Watch for overlapping pilgrims and check the guard’s grip. At camp, approach each witness from both sides, check head tracking, single nameplate and Talk, then change quest stage. Verify no duplicate figures or interaction prompts. Unrecorded dialogue should show subtitles without murmurs.

| Time | What to look for in Studio |
|---|---|
| 0:00–0:05 | The swinging bronze bell reads against lit inscriptions and airborne gold dust. |
| 0:05–0:16 | The procession passes under the aqueduct. The dome and sun stay visible during the push toward the capital. |
| 0:16–0:23 | The low camera clears the balcony. The crown, mask, red mantle and fluttering banners frame the king. |
| 0:23–0:37 | Witnesses bow, the king raises his arm and the five Monoliths light up as the three lines change. |
| 0:37–0:47 | The sun fractures before the pillars collapse. Check for a hitch on entry and rubble crossing the camera. |
| 0:47–0:58 | The toppled head repeats the mask from the balcony. A single guard holds the banner. |
| 0:58–1:10 | The selected character breathes and rises in the center casket. Check weapons, hair, shoulders and the rim for clipping. |
| 1:10–1:17 | The red mantle moves against the turquoise light. “Rise, Unremembered.” appears above the gold title. |
| 1:17–1:22 | The avenue fades into the playable Sepulchre just after 1:20. Confirm the camera, biome and HUD return after either completion or a skip. |

## Manual review once testing resumes

1. Start from an empty account. Create each class across disposable accounts. Record menu-to-motion time, appearance and starter gear. Watch all nine shots, then repeat with Space, touch Skip and gamepad B on separate slots. Check letterbox, subtitle wrapping, camera subject, field of view, controls, jumping and HUD after each exit. Verify no local scenery or color grade remains.
2. Interrupt the opening during load and during the live character reveal. Disconnect, respawn and rejoin. Verify there is always a way back to control. Test delayed replication, absent music, failed asset loading and a client that sends no acknowledgement. Check a v3 save, an old v4 false bit and three occupied slots. Compare inventory IDs, storage, invested stats, equipment, checkpoints, flags and death marker before and after two rejoins.
3. Walk from (-14,143) toward decreasing Z. Check the bell, hidden aisle, alternate path past the husk and scarab, guard, parry, heavy punish, healing, equipment, exit vista and actual Threshold rest. Die inside and outside. Check tomb return before exit and checkpoint return afterwards. Verify optional prompts on keyboard, touch and gamepad. Measure the 15–25 minute goal with new players.
4. Open the journal, dismiss the guide, collect evidence before and after meeting each NPC and visit each stage. Verify dialogue choices, original trade and quest access, hostile Vael and the Maiden fallback. Check the journal after changing slots. Walk to all 16 half seals, both dungeons, eight checkpoints and nine shortcuts. Check collision, sight lines and weather. Repeat rewards after reconnect.
5. Run solo, then a four-person party alongside an unrelated fifth player. Run simultaneous attempts and both orders. Verify 30s Khem-Ra and 34s Ankh-Vor first introductions and 10s transitions at 60% and 70%. Repeat with all veterans and then one new slot. Skip on one client. Check other views, movement, AI, damage and delayed hazards during the wait. Test death, disconnect, missing acknowledgement, wipe, repeated entry and late readiness. Confirm a fresh scene cannot be released by a stale token.
6. Win through ordinary combat for every class. Verify phase floors, wing and armor motion, cover, posture, tells, recovery, Sand-Strider, first-clear Essence, contribution and practice rewards. Skip defeat. Revisit NPCs after each win. Ring the bell with zero, one and both victories. Check the 30-second conclusion, repeated interaction, chapter state after rejoin, continued party play and all four sealed borders.
7. On desktop, low-end phone and gamepad record device, input, viewport, ping, frame times, streaming stalls, camera clipping, overlapping controls and audio. Capture Output errors, scene token, slot, location and last action for failures. Use fresh players to record first rest, first encounter with each boss, deaths, level and Essence spent at each milestone, detours, confusing objectives and ending time. Compare against 6–10 hours first journey and 12–16 completionist. No pacing or level-at-ending results are available.

## Assets and open work

| Asset | Current fallback and replacement point | Review |
|---|---|---|
| Opening environments, emperor, ruins, witnesses and cloth | R15 actors with procedural costumes and scenery. An unavailable avatar falls back to a shroud or R15 silhouette. | Authored meshes, textures and cloth detail remain open. Check framing, light, glyphs and set creation cost on phones. |
| Gardens and Maiden | Local projection with the shared Maiden R15 costume in client/Controllers/FilmStage. | Review art, scale and pop-in. |
| Narrator, witnesses, boss lines | Opening audio is intentionally empty. Unrecorded NPC lines are silent. Films and NPCDatabase supply dialogue. | Supply authorized recordings and time against lines on all inputs. |
| District, danger, boss and chapter score | Empty ChapterSound.score and existing boss music slots. Wind and registry effects supply ambience. | Supply approved audio IDs, check permissions, transitions and mix. |
| Actor and creature performances | Procedural poses, segmented cloth, a temporary character copy and a live character reveal. | Full-body awakening, joint contacts, collapse, restraint break, camera framing and transitions need art review. |
| Prior asset report 203785492 | Historical 18R type mismatch. No new ID assigned. | Check current Studio Output before attributing it to this place. |

## Evidence limits

The mock world uses flat ground and scripted relocation. A successful interaction under it cannot establish physical accessibility. The boss checks apply scripted damage. The journal and client rendering still need validation. One run stopped at the Threshold rest assertion followed by two successful reruns. The underlying variability remains unresolved. The seven historical simulations were already failing at baseline. A partial mock update adds screen size, a color keypoint constructor and camera children. The most recent client, bosses and narrative attempts still stopped at Gilt.button because the mock lacks UI event signals. Older scenarios also assume retired public bosses, the old guide and legacy content. Preserve those historical assertions separately when bringing the scenarios up to date.
