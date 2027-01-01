// Static facts about this release, shown on the page.
export const playtestSteps = [
  "Press Play: no Output errors, you appear beside the Threshold monolith",
  "Rest: level up, store an item, fast travel, husks respawn",
  "Loot the greatsword under-levelled and feel the slow swing",
  "Die and retrieve essence; die twice and it is gone",
  "Pass the fog: boss bar fades in, no walking out",
  "3-player test: sign, summon, invade, friendly fire, tints and name tags",
  "150 ms lag: PvP feels fair, no false anti-cheat corrections",
  "Phone emulator: prompts, HUD and menus are usable",
];

export const downloads = [
  {
    href: "/downloads/Ozymandian-Latest.rbxlx",
    file: "Ozymandian Latest.rbxlx",
    title: "Game place (.rbxlx)",
    detail: "Open in Roblox Studio and press Play. Replaces roblox-game/build.",
  },
  {
    href: "/downloads/ozymandian-phase4-5.patch",
    file: "ozymandian-phase4-5.patch",
    title: "Git patch",
    detail: "Apply on top of your “phase 3” commit: git apply ozymandian-phase4-5.patch",
  },
  {
    href: "/downloads/ozymandian-source.zip",
    file: "ozymandian-source.zip",
    title: "Source (.zip)",
    detail: "The updated roblox-game folder, with tests and README.",
  },
];

export const features = [
  {
    title: "Monoliths",
    body: "Kindle and rest: full restore, vials refilled, world enemies rebuilt, plus level up, storage and fast travel.",
  },
  {
    title: "Bloodstain",
    body: "Essence drops where you fall. Retrieve it, or die again and lose it for good.",
  },
  {
    title: "Gear and levels",
    body: "Eight equipment slots, 4 weapons, relics. Unmet requirements slow you and cut effect by 80%. Cost = 50 × level^1.5.",
  },
  {
    title: "World",
    body: "Fog gate, one-way shortcut, corpses with loot, a Traveller to talk to and four roaming husks.",
  },
  {
    title: "Summons and invasions",
    body: "1 host, 2 golden phantoms, 1 crimson invader in one server, with lag-compensated PvP.",
  },
  {
    title: "Guard and HUD",
    body: "Server checks for speed, teleport, flight, no-clip and packet abuse. Ghosting bars, boss bar, d-pad slots.",
  },
];

export const controls = [
  ["E", "Use, rest, retrieve, talk"],
  ["LMB · R · RMB", "Attack, heavy, guard"],
  ["F · G", "Weapon art, vial"],
  ["Space · Shift", "Jump or roll, sprint"],
  ["Q", "Lock on"],
  ["I · M · J", "Gear, worlds, journal"],
];

export const checksRun = [
  ["131", "rule checks"],
  ["194", "simulated server and client checks"],
  ["0", "strict-mode type errors"],
];
