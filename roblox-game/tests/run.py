#!/usr/bin/env python3
"""Bundles the pure modules with the spec and runs them under the standalone luau CLI."""
import pathlib, re, shutil, subprocess, sys, tempfile

root = pathlib.Path(__file__).resolve().parent.parent
modules = {
    "CombatConfig": "src/shared/Config/CombatConfig.luau",
    "Boss": "src/shared/Config/BossConfig.luau",
    "SM": "src/shared/Combat/CharacterStateMachine.luau",
    "Geometry": "src/shared/Combat/Geometry.luau",
    "Spring": "src/shared/Util/Spring.luau",
}
out = []
for name, path in modules.items():
    source = (root / path).read_text().replace("--!strict", "")
    source = re.sub(r"local Config = require\(script[^)]*\)", "local Config = CombatConfig", source)
    source = source.replace("export type", "type")
    out.append(f"local {name} = (function()\n{source}\nend)()\n")
out.append((root / "tests/spec.luau").read_text())

luau = sys.argv[1] if len(sys.argv) > 1 else shutil.which("luau")
if not luau:
    sys.exit("luau CLI not found: python3 tests/run.py /path/to/luau")
with tempfile.TemporaryDirectory() as tmp:
    bundle = pathlib.Path(tmp) / "bundle.luau"
    bundle.write_text("".join(out))
    sys.exit(subprocess.run([luau, str(bundle)]).returncode)
