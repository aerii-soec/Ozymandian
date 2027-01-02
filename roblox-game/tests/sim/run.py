#!/usr/bin/env python3
"""Runs the real server scripts against the mini engine under the standalone luau CLI."""
import pathlib, shutil, subprocess, sys, tempfile

here = pathlib.Path(__file__).resolve().parent
src = here.parent.parent / "src"
out = [(here / "engine.luau").read_text(), "local MODULES = {}\nlocal CACHE = {}\n"]

def register(path, dotted):
    source = path.read_text().replace("--!strict", "")
    out.append(f'MODULES["{dotted}"] = function(script, require)\n{source}\nend\n')

for f in sorted((src / "shared").rglob("*.luau")):
    register(f, "Shared/" + f.relative_to(src / "shared").with_suffix("").as_posix())
for folder in ("Services", "AI"):
    for f in sorted((src / "server" / folder).rglob("*.luau")):
        register(f, f"Server/{folder}/" + f.relative_to(src / "server" / folder).with_suffix("").as_posix())
for f in sorted((src / "server" / "Security").glob("*.luau")):
    register(f, "Server/Security/" + f.stem)
register(src / "server" / "Main.server.luau", "Server/Main")
for f in sorted((src / "server" / "Data").glob("*.luau")):
    register(f, "Server/Data/" + f.stem)
register(here / "fake_profileservice.luau", "Server/Vendor/ProfileService")
register(src / "StanzaData.luau", "Stanzas/StanzaData")
for f in sorted((src / "client" / "Controllers").rglob("*.luau")):
    register(f, "Client/Controllers/" + f.relative_to(src / "client" / "Controllers").with_suffix("").as_posix())
register(src / "client" / "Main.client.luau", "Client/Main")

out.append('''
local function node(name, parent) local n = Instance.new("ModuleScript"); n.Name = name; n.Parent = parent; return n end
local RS = game:GetService("ReplicatedStorage")
local roots = { Shared = node("Shared", node("Ozymandian", RS)), Server = node("Server", game:GetService("ServerScriptService")), Client = node("Client", game:GetService("StarterPlayer")) }
roots.Stanzas = RS
local paths = {}
for path in MODULES do
	local parts = string.split(path, "/")
	local at = roots[parts[1]]
	for i = 2, #parts do at = at:FindFirstChild(parts[i]) or node(parts[i], at) end
	paths[at] = path
end
local function load(instance)
	local path = paths[instance]
	if CACHE[path] == nil then CACHE[path] = MODULES[path](instance, load) or true end
	return CACHE[path]
end
function BOOT() load(roots.Server.Main) end
function LOADSHARED(path) local at = roots.Shared; for _, name in string.split(path, "/") do at = at:FindFirstChild(name) end return load(at) end
function BOOT_CLIENT() load(roots.Client.Main) end
function CLIENT(name) local at = roots.Client.Controllers; for _, part in string.split(name, "/") do at = at:FindFirstChild(part) end return load(at) end
function SECURITY(name) return load(roots.Server.Security[name]) end
function SCRIPT(side) return if side == "client" then roots.Client.Main else roots.Server.Main end
function LOAD(name) return load(roots.Server.Services[name]) end
function SERVER(path) local at = roots.Server; for _, name in string.split(path, "/") do at = at:FindFirstChild(name) end return load(at) end
-- Historical scenarios start with an existing v3 character and explicitly Continue it.
function SEED_LEGACY(player)
    SERVER("Vendor/ProfileService")
    local schema = SERVER("Data/ProfileSchema")
    local legacy = schema.template()
    schema.grantStarter(legacy)
    legacy.Version = 3
    SIM.saves["Player_" .. player.UserId] = legacy
end
function ROSTER(player, request)
    return RS.Ozymandian.Remotes.Roster.OnServerInvoke(player, {
        name="Roster", payload=request, sentAt=SIM.time, seq=1,
    })
end
function SELECT_SLOT(player)
    local cards = ROSTER(player, {action="List"})
    assert(cards.ok, cards.error)
    local action = if #cards.cards == 0 then "Create" else "Continue"
    local result = ROSTER(player,{action=action,revision=cards.revision,slot=1,class="Knight",color="Ochre"})
    assert(result.ok,result.error)
end
''')
scenario = here / (sys.argv[2] if len(sys.argv) > 2 else "scenario.luau")
if scenario.name == "world18r.luau":
    import csv, json
    manifest = src.parent.parent / "09- Production and Roadmap/Region 1 Launch/World Rebuild/Location Manifest.json"
    rows = json.loads(manifest.read_text(encoding="utf-8-sig"))
    with manifest.with_suffix(".csv").open(encoding="utf-8-sig", newline="") as f:
        assert list(csv.DictReader(f)) == [{k: str(v) for k, v in row.items()} for row in rows]
    out.append("local manifest = {\n")
    for row in rows:
        fields = ", ".join(f"{k}={json.dumps(v, ensure_ascii=False)}" for k, v in row.items())
        out.append("{" + fields + "},\n")
    out.append("}\n")
out.append(scenario.read_text())

if __import__("os").environ.get("KEEP"): (pathlib.Path("/tmp/sim_bundle.luau")).write_text("".join(out))
luau = sys.argv[1] if len(sys.argv) > 1 else shutil.which("luau")
if not luau:
    sys.exit("luau CLI not found: python3 tests/sim/run.py /path/to/luau")
with tempfile.TemporaryDirectory() as tmp:
    bundle = pathlib.Path(tmp) / "sim.luau"
    bundle.write_text("".join(out))
    sys.exit(subprocess.run([luau, str(bundle)]).returncode)
