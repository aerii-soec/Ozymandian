---
name: roblox-3d-model
description: Optimize and prepare 3D models for Roblox using Blender in a strict pipeline: merge by distance, decimate to 7k triangles, recolorize with 6 flat colors, dissolve degenerate geometry, delete loose elements, shade smooth by angle, and export/send as GLB.
---

# Roblox 3D Model Pipeline

Process any input 3D model (`.fbx`, `.obj`, `.glb`, `.gltf`, `.blend`, etc.) into a clean, Roblox-ready `.glb` asset.

## Strict Execution Order

Execute these steps in **exact order**. Do not reorder steps, as geometry cleanup, triangle budgeting, and normal smoothing depend on prior steps.

1. **Merge by Distance**
   - Join separate mesh parts if preparing a single unified Roblox MeshPart (apply transforms first: location/rotation/scale as appropriate, or scale/rotation).
   - Enter Edit Mode on all vertices and run **Merge by Distance** (default threshold: `0.0001`–`0.001` depending on model scale) to weld duplicate/overlapping vertices.

2. **Decimate to 7,000 Triangles**
   - Compute the total triangle count across the mesh (`sum(max(len(p.vertices) - 2, 1) for p in mesh.polygons)`).
   - If total triangles > `7000`, apply a **Decimate** modifier (`COLLAPSE`, `use_collapse_triangulate=True`) with `ratio = 7000 / current_triangles`.
   - Apply the modifier and verify the resulting triangle count is `<= 7000` (if slightly over due to rounding/topology, run a small second pass or triangulate and re-decimate to `<= 7000`).

3. **Recolorize with 6 Flat Colors**
   - Reduce the model's color palette to **at most 6 flat colors**:
     - Sample/cluster existing material colors, base textures, or vertex colors into 6 representative colors (e.g., via k-means / median-cut), or map to a target 6-color flat palette.
     - Create 6 flat `Principled BSDF` materials (uniform solid base color, `Roughness = 0.8–1.0`, `Metallic = 0.0`, no image textures unless baking to a 6-color palette).
     - Assign each face to the nearest of the 6 flat-color materials (or bake/assign crisp per-face flat colors), and purge unused material slots.

4. **Degenerate Dissolve + Delete Loose, then Shade Smooth by Angle**
   - Enter Edit Mode and select all geometry:
     1. Run **Degenerate Dissolve** (`dissolve_degenerate`, threshold `0.0001`) to remove zero-area faces and zero-length edges created during decimation.
     2. Select all and run **Delete Loose** (`delete_loose` with vertices + edges enabled) to strip stray vertices and edges.
   - Return to Object Mode and apply **Shade Smooth by Angle** (e.g., `30°` / `0.5236 rad`):
     - **Blender 4.1+**: `bpy.ops.object.shade_smooth_by_angle(angle=math.radians(30))` (or Smooth by Angle modifier).
     - **Blender 3.x – 4.0**: `bpy.ops.object.shade_smooth()` with `mesh.use_auto_smooth = True` and `mesh.auto_smooth_angle = math.radians(30)`.

5. **Send / Export as GLB**
   - Export only the processed model (`use_selection=True`, `export_apply=True`) as binary `.glb` (`export_format='GLB'`).
   - Return or attach the final `.glb` file path and report final metrics.

---

## Reference Blender Headless Script

Run via: `blender --background --python process_roblox_model.py -- <input_path> <output.glb>`

```python
import sys
import math
import bpy
import bmesh
from mathutils import Color

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def import_model(filepath):
    ext = filepath.lower().rsplit(".", 1)[-1]
    if ext in ("glb", "gltf"):
        bpy.ops.import_scene.gltf(filepath=filepath)
    elif ext == "fbx":
        bpy.ops.import_scene.fbx(filepath=filepath)
    elif ext == "obj":
        bpy.ops.wm.obj_import(filepath=filepath)
    elif ext == "blend":
        bpy.ops.wm.open_mainfile(filepath=filepath)
    else:
        raise ValueError(f"Unsupported input format: {ext}")

def get_mesh_objects():
    return [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]

def join_meshes(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return obj

def count_triangles(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = eval_obj.to_mesh()
    mesh.calc_loop_triangles()
    tri_count = len(mesh.loop_triangles)
    eval_obj.to_mesh_clear()
    return tri_count

def merge_by_distance(obj, threshold=0.0001):
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=threshold)
    bpy.ops.object.mode_set(mode="OBJECT")

def decimate_to_limit(obj, target_tris=7000):
    current = count_triangles(obj)
    if current <= target_tris:
        return
    ratio = max(0.01, (target_tris * 0.98) / current)
    mod = obj.modifiers.new(name="RobloxDecimate", type="DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, ratio)
    mod.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)

    # Second pass if still slightly above target
    after = count_triangles(obj)
    if after > target_tris:
        mod2 = obj.modifiers.new(name="RobloxDecimatePass2", type="DECIMATE")
        mod2.decimate_type = "COLLAPSE"
        mod2.ratio = max(0.01, target_tris / after)
        mod2.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod2.name)

def extract_face_colors(obj):
    """Extract an approximate RGB tuple per polygon from existing materials."""
    mat_colors = []
    for mat in obj.data.materials:
        rgb = (0.7, 0.7, 0.7)
        if mat and mat.use_nodes:
            bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf:
                c = bsdf.inputs["Base Color"].default_value
                rgb = (c[0], c[1], c[2])
        elif mat:
            rgb = tuple(mat.diffuse_color[:3])
        mat_colors.append(rgb)

    face_colors = []
    for poly in obj.data.polygons:
        if mat_colors and poly.material_index < len(mat_colors):
            face_colors.append(mat_colors[poly.material_index])
        else:
            face_colors.append((0.7, 0.7, 0.7))
    return face_colors

def quantize_palette(colors, k=6):
    """Simple deterministic k-means color quantization to <= k colors."""
    unique = list(dict.fromkeys(colors))
    if len(unique) <= k:
        return unique

    # Initialize centroids evenly from sorted luminance
    unique_sorted = sorted(unique, key=lambda c: 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2])
    step = len(unique_sorted) / k
    centroids = [unique_sorted[int(i * step)] for i in range(k)]

    for _ in range(12):
        clusters = [[] for _ in range(k)]
        for c in colors:
            idx = min(
                range(k),
                key=lambda i: sum((c[ch] - centroids[i][ch]) ** 2 for ch in range(3)),
            )
            clusters[idx].append(c)
        new_centroids = []
        for i, cl in enumerate(clusters):
            if cl:
                new_centroids.append(tuple(sum(p[ch] for p in cl) / len(cl) for ch in range(3)))
            else:
                new_centroids.append(centroids[i])
        centroids = new_centroids
    return centroids

def recolorize_six_flat(obj):
    face_colors = extract_face_colors(obj)
    palette = quantize_palette(face_colors, k=6)

    obj.data.materials.clear()
    for i, rgb in enumerate(palette):
        mat = bpy.data.materials.new(name=f"FlatColor_{i+1}")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
            bsdf.inputs["Roughness"].default_value = 0.9
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = 0.1
            elif "Specular" in bsdf.inputs:
                bsdf.inputs["Specular"].default_value = 0.1
        obj.data.materials.append(mat)

    for poly, c in zip(obj.data.polygons, face_colors):
        nearest_idx = min(
            range(len(palette)),
            key=lambda i: sum((c[ch] - palette[i][ch]) ** 2 for ch in range(3)),
        )
        poly.material_index = nearest_idx

def cleanup_and_shade(obj, angle_deg=30.0):
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")

    # 4a. Degenerate dissolve
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.dissolve_degenerate(threshold=0.0001)

    # 4b. Delete loose verts/edges
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.delete_loose(use_verts=True, use_edges=True, use_faces=False)

    bpy.ops.object.mode_set(mode="OBJECT")

    # 4c. Shade smooth by angle (Blender 4.1+ vs 3.x/4.0)
    angle_rad = math.radians(angle_deg)
    if bpy.app.version >= (4, 1, 0):
        bpy.ops.object.shade_smooth_by_angle(angle=angle_rad)
    else:
        bpy.ops.object.shade_smooth()
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = angle_rad

def export_glb(obj, output_path):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
    )

def main():
    argv = sys.argv[sys.argv.index("--") + 1 :]
    input_path, output_path = argv[0], argv[1]

    clear_scene()
    import_model(input_path)
    meshes = get_mesh_objects()
    if not meshes:
        raise RuntimeError("No mesh objects found in input file.")

    obj = join_meshes(meshes)

    # 1. Merge by distance
    merge_by_distance(obj, threshold=0.0001)

    # 2. Decimate to 7k triangles
    decimate_to_limit(obj, target_tris=7000)

    # 3. Recolorize with 6 flat colors
    recolorize_six_flat(obj)

    # 4. Degenerate dissolve + delete loose, then shade smooth by angle
    cleanup_and_shade(obj, angle_deg=30.0)

    # 5. Export as GLB
    export_glb(obj, output_path)
    print(f"Done: {output_path} | Tris: {count_triangles(obj)} | Materials: {len(obj.data.materials)}")

if __name__ == "__main__":
    main()