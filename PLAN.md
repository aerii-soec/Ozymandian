# Ozymandian - Master Development & Roadmap Plan

> **Region 1 release planning update (2027-01-02):** Start with [CODEX_REGION1.md](CODEX_REGION1.md) and the [canonical release plan](09-%20Production%20and%20Roadmap/Region%201%20Launch/README.md). This older file is retained for reference and does not define current release scope.

## 1. Project Overview & Aesthetic Direction
"Ozymandian" is an atmospheric 3D desert exploration experience inspired by Percy Bysshe Shelley's poem *Ozymandias*. Players traverse a desolate, boundless ocean of sand to discover the shattered remains of a forgotten empire, decipher ancient inscriptions, and reflect on the impermanence of power.

---

## 2. Priority 1: Comprehensive Mobile Controls & Touch UX

### 2.1 Dual-Zone Touch System
- **Left Screen Area (Movement):**
  - Implement a dynamic floating virtual joystick with visual feedback (base ring + active knob).
  - Handles 8-directional movement (Forward, Backward, Strafe Left/Right).
- **Right Screen Area (Camera Look):**
  - Full touch-drag camera look area with pitch/yaw clamping and smooth inertia damping.
  - Multi-touch handling: Ensure moving with the left joystick does not freeze or conflict with right-thumb camera panning.

### 2.2 Virtual Action Buttons (Mobile HUD)
- Add on-screen touch buttons (bottom-right overlay) with haptic feedback (where supported):
  - **[JUMP]**: Player jump action.
  - **[SPRINT]**: Toggle or hold sprint across open dunes.
  - **[INTERACT / EXAMINE]**: Triggers when near ruins, tablets, or the Pedestal.
  - **[JOURNAL / MAP]**: Opens the collected poem stanzas and discovery log.
- Include a **[GYRO / TILT]** toggle option for optional device-tilt camera aiming.

### 2.3 Mobile Layout & Viewport Polish
- Implement `touch-action: none` on the canvas to prevent page bounce, swipe-to-refresh, or accidental zooming.
- Support `env(safe-area-inset-*)` for notched displays and dynamic island cutouts.
- Responsive font scaling and modal sizing for smaller smartphone screens.

---

## 3. Priority 2: Core Gameplay & Discovery Loop

### 3.1 Monument & Relic Discovery System
- Scatter 5 distinct ruin sites across the desert:
  1. *The Trunkless Legs of Stone* (Main landmark).
  2. *The Half-Sunk Shattered Visage*.
  3. *The Pedestal of Despair* ("Look on my Works, ye Mighty, and despair!").
  4. *The Collapsed Colonnade*.
  5. *The Sunk Obelisk*.
- Approaching a landmark triggers spatial audio cues, camera depth-of-field focus, and UI prompt.

### 3.2 Inscription & Stanza Collection
- Interacting with each landmark unlocks one stanza of the poem in the player's Journal.
- Unlocking all stanzas triggers the "Boundless and Bare" climax event (ambient sky shift and panoramic camera sweep).

### 3.3 Relic Dusting / Sand Clearing Mechanic
- Hold or swipe on highlighted buried relics to clear sand and reveal ancient hieroglyphs/reliefs.

---

## 4. Priority 3: Visual, Shader & Audio Polish

### 4.1 Sand & Terrain Enhancements
- **Footprints / Trail Shader:** Leave temporary trail depressions in the sand dunes behind the player that gradually blow away over time.
- **Dune Rim Glint:** Sand sparkle/specular shader effect catching sunlight on dune ridges.

### 4.2 Dynamic Weather & Day/Night Cycle
- Periodic sandstorm events:
  - Rising wind velocity, sand particle density increases, fog density closes in, audio intensifies.
- Time of Day Cycle:
  - Harsh midday sun -> Golden hour long shadows -> Violet twilight -> Starry desert night.

### 4.3 Procedural Audio System
- Footstep sounds matching movement speed on soft sand vs. stone ruins.
- Wind layer dynamically modulating based on player altitude on top of dunes.
- Low resonant drone chords when discovering colossal statue fragments.

---

## 5. Priority 4: Performance, Settings & Polish

### 5.1 Mobile Performance Tiering
- Dynamic resolution scaling (0.75x–1.0x) on mobile devices to sustain 60 FPS.
- Particle limiters for sand dust on low-tier mobile GPUs.
- Geometry LOD (Level of Detail) on distant ruins and sand meshes.

### 5.2 Accessibility & Settings Menu
- Camera Sensitivity slider (Independent for X/Y and Touch/Mouse).
- Invert Y-axis option.
- Graphics quality presets: **Low (Mobile-Optimized)**, **Medium**, **High (Cinematic Post-Processing)**.
- Fullscreen / Photo Mode toggle (hides all UI and provides FOV adjustments).

---

## 6. Implementation Checklist for Next Iteration

- [ ] **Task 1:** Create `TouchControls.tsx` / `MobileControls.js` module featuring dual-touch (Left: Dynamic Joystick, Right: Swipe Look Area).
- [ ] **Task 2:** Add virtual buttons for Jump, Sprint, and Interact to the mobile HUD.
- [ ] **Task 3:** Fix touch event listeners (`pointerdown`, `pointermove`, `pointerup`) with unique pointer IDs to allow simultaneous multi-touch.
- [ ] **Task 4:** Create Landmark detection trigger system with on-screen interact prompts for both Desktop (Key `E`) and Mobile (Tap button).
- [ ] **Task 5:** Implement Stanza Journal modal accessible via UI button.
- [ ] **Task 6:** Optimize render loop with adaptive pixel ratio on mobile browsers.
