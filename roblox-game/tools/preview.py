#!/usr/bin/env python3
"""Offline isometric render of the monument voxels (no Studio needed).
Usage: python3 tools/preview.py /path/to/luau out.png [MonumentId]  (close-up, per voxel)"""
import math, pathlib, subprocess, sys, tempfile
from PIL import Image, ImageDraw

root = pathlib.Path(__file__).resolve().parent.parent
def mod(p):
    return (root / p).read_text().replace("--!strict", "").replace("export type", "type")
only = sys.argv[3] if len(sys.argv) > 3 else ""
script = f"""local Mesher = (function()\n{mod('src/shared/World/VoxelMesher.luau')}\nend)()
local Shapes = (function()\n{mod('src/shared/World/MonumentShapes.luau')}\nend)()
local only = "{only}"
for _, m in Shapes.List do
  if only ~= "" and m.id ~= only then continue end
  for _, p in m.pieces do
    local nx, ny, nz, v = p.size[1], p.size[2], p.size[3], p.voxel
    local function sample(i, j, k)
      local x, y, z = (i + 0.5 - nx / 2) * v, (j + 0.5) * v, (k + 0.5 - nz / 2) * v
      if not p.fill(x, y, z) then return nil end
      return if p.accent and p.accent(x, y, z) then 2 else 1 end
    local boxes = if only == "" then Mesher.mesh(nx, ny, nz, sample) else {{}}
    if only ~= "" then
      for i = 0, nx - 1 do for j = 0, ny - 1 do for k = 0, nz - 1 do
        if sample(i, j, k) then table.insert(boxes, {{ x = i, y = j, z = k, w = 1, h = 1, d = 1, key = sample(i, j, k) }}) end
      end end end
    end
    for _, b in boxes do
      print(m.id, if b.key == 2 then "shadow" else p.palette, (b.x + b.w / 2 - nx / 2) * v, (b.y + b.h / 2) * v, (b.z + b.d / 2 - nz / 2) * v,
        b.w * v, b.h * v, b.d * v, p.at[1], p.at[2], p.at[3], p.tilt[1], p.tilt[2], p.tilt[3])
    end
  end
end
"""
with tempfile.TemporaryDirectory() as tmp:
    f = pathlib.Path(tmp) / "p.luau"; f.write_text(script)
    out = subprocess.run([sys.argv[1], str(f)], capture_output=True, text=True, check=True).stdout

COL = {"sandstone": (200, 165, 112), "dark": (122, 100, 82), "pale": (215, 195, 155), "sand": (206, 176, 122), "shadow": (112, 90, 62)}
def rot(p, rx, ry, rz):  # CFrame.Angles order: X * Y * Z
    x, y, z = p
    c, s = math.cos(rz), math.sin(rz); x, y = c*x - s*y, s*x + c*y
    c, s = math.cos(ry), math.sin(ry); x, z = c*x + s*z, -s*x + c*z
    c, s = math.cos(rx), math.sin(rx); y, z = c*y - s*z, s*y + c*z
    return (x, y, z)

mons, counts = {}, {}
for line in out.split("\n"):
    if not line: continue
    t = line.split(); mid, pal = t[0], t[1]
    cx, cy, cz, w, h, d, ax, ay, az, rx, ry, rz = map(float, t[2:])
    r = [math.radians(a) for a in (rx, ry, rz)]
    counts[mid] = counts.get(mid, 0) + 1
    faces = []
    for axis in range(3):
        for sign in (-1, 1):
            u, v = [i for i in range(3) if i != axis]
            corners = []
            for su, sv in ((-1,-1),(1,-1),(1,1),(-1,1)):
                p = [cx, cy, cz]; size = (w, h, d)
                p[axis] += sign*size[axis]/2; p[u] += su*size[u]/2; p[v] += sv*size[v]/2
                q = rot(p, *r); corners.append((q[0]+ax, q[1]+ay, q[2]+az))
            n = [0,0,0]; n[axis] = sign
            faces.append((corners, rot(n, *r), pal))
    mons.setdefault(mid, []).extend(faces)

W, S = (700, 16) if only else (420, 6)
img = Image.new("RGB", (W*len(mons), 520), (232, 214, 184)); draw = ImageDraw.Draw(img)
yaw, pitch = math.radians(-6 if only else -28), math.radians(18)
def view(p):
    x, y, z = p
    c, s = math.cos(yaw), math.sin(yaw); x, z = c*x + s*z, -s*x + c*z
    c, s = math.cos(pitch), math.sin(pitch); y, z = c*y - s*z, s*y + c*z
    return (x, y, z)
for i, (mid, faces) in enumerate(mons.items()):
    draw.rectangle([W*i, 420, W*(i+1), 520], fill=(206, 176, 122))
    polys = []
    for corners, n, pal in faces:
        if view(n)[2] <= 0: continue
        pts = [view(c) for c in corners]
        if max(c[1] for c in corners) < 0: continue
        light = 0.55 + 0.45*max(0, n[0]*-0.4 + n[1]*0.75 + n[2]*0.5)
        polys.append((sum(p[2] for p in pts)/4, [(W*i+W/2+p[0]*S, 450-p[1]*S) for p in pts], tuple(int(k*light) for k in COL[pal])))
    for _, pts, color in sorted(polys, key=lambda q: q[0]):
        draw.polygon(pts, fill=color)
    draw.text((W*i+10, 10), f"{mid}: {counts[mid]} parts", fill=(40, 30, 20))
img.save(sys.argv[2]); print(counts, sum(counts.values()))
