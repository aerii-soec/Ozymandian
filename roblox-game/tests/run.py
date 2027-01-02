#!/usr/bin/env python3
"""Bundles the pure modules with the spec and runs them under the standalone luau CLI."""
import pathlib, re, shutil, subprocess, sys, tempfile

root = pathlib.Path(__file__).resolve().parent.parent
modules = {
    "ItemDatabase": "src/shared/Data/ItemDatabase.luau",
    "EquipLoadConfig": "src/shared/Config/EquipLoadConfig.luau",
    "Avatars": "src/shared/Data/Avatars.luau",
    "ClassDatabase": "src/shared/Data/ClassDatabase.luau",
    "Mastery": "src/shared/Stats/Mastery.luau",
    "Formulas": "src/shared/Stats/Formulas.luau",
    "Guard": "src/shared/Network/Guard.luau",
    "RateLimiter": "src/shared/Network/RateLimiter.luau",
    "ProgressionFlags": "src/shared/Data/ProgressionFlags.luau",
    "ProfileSchema": "src/server/Data/ProfileSchema.luau",
    "AccountSchema": "src/server/Data/AccountSchema.luau",
    "Janitor": "src/shared/Util/Janitor.luau",
    "CombatConfig": "src/shared/Config/CombatConfig.luau",
    "Boss": "src/shared/Config/BossConfig.luau",
    "SM": "src/shared/Combat/CharacterStateMachine.luau",
    "Geometry": "src/shared/Combat/Geometry.luau",
    "Spring": "src/shared/Util/Spring.luau",
    "Factions": "src/shared/Multiplayer/Factions.luau",
    "LagCompensation": "src/shared/Multiplayer/LagCompensation.luau",
    "IntegrityRules": "src/shared/Security/IntegrityRules.luau",
    "GhostBar": "src/shared/UI/GhostBar.luau",
    "Targeting": "src/shared/Interaction/Targeting.luau",
}
out = []
for name, path in modules.items():
    source = (root / path).read_text().replace("--!strict", "")
    # requires between bundled pure modules become plain local references
    source = re.sub(r"local Types = require\([^\n]*\)\n", "", source)
    source = re.sub(r"local Shared = [^\n]*\n", "", source)
    source = re.sub(r"local (\w+)\s*=\s*require\([^\n]*?(\w+)\)\n",
        lambda m: f"local {m[1]} = {m[2]}\n" if m[1] != m[2] else "", source)
    source = re.sub(r"Types\.\w+(<[^>]*>)?", "any", source)
    source = source.replace("export type", "type")
    out.append(f"local {name} = (function()\n{source}\nend)()\n")
    if name == "SM":
        out.append("local CharacterStateMachine = SM\n")
out.append((root / "tests/spec.luau").read_text())

luau = sys.argv[1] if len(sys.argv) > 1 else shutil.which("luau")
if not luau:
    sys.exit("luau CLI not found: python3 tests/run.py /path/to/luau")
with tempfile.TemporaryDirectory() as tmp:
    bundle = pathlib.Path(tmp) / "bundle.luau"
    bundle.write_text("".join(out))
    sys.exit(subprocess.run([luau, str(bundle)]).returncode)
