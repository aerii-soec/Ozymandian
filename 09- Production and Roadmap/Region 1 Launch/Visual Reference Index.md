# Visual reference sheets — asset planning, not production assets
Original concept art bundled in Visual References/ (grouped compressed JPEGs to reduce repository size: no single-item or single-mob image files). The written tables are authoritative for numbering and names; if the generated sheet has a mislabeled item, count, extra decoration, or inaccurate silhouette, follow the written catalog and correct the asset at modeling stage. These images are not Roblox meshes, textures, animation rigs, asset IDs, or final UI. Do not trace/copy unrelated game assets.
 
| Sheet | Subjects in reading order | Authoritative IDs / mapping |
|---|---|---|
|[Weapons A (01–10)](Visual%20References/Weapons%20A.jpg)|10 original weapon designs|Equipment Catalog and Weapon Skills weapon IDs 01–10|
|[Weapons B (11–20)](Visual%20References/Weapons%20B.jpg)|10 original weapon designs|weapon IDs 11–20|
|[Body outfits (01–10)](Visual%20References/Body%20Outfits.jpg)|10 full outfit designs|body outfit IDs 01–10|
|[Shields and accessories (01–12)](Visual%20References/Shields%20and%20Accessories.jpg)|4 shields + 8 accessories|shield/accessory image row numbers|
|[Premium avatar collection (01–04)](Visual%20References/Premium%20Avatars.jpg)|4 collection outfits + coordinating weapon/accessory skins|Premium Avatars and Visual Equipment bundle IDs 01–04|
|[Hostile mobs A (01–10)](Visual%20References/Mobs%20A.jpg)|10 hostile types|Enemies and Bosses bestiary rows 01–10|
|[Talisman icons (01–06)](Visual%20References/Talisman%20Icons.jpg)|6 inventory-only symbols|talisman table order 01–06, no wearable models|
|[Mobile layouts](Visual%20References/Mobile%20Layouts.jpg)|2 mobile UI concepts in one image|Mobile UX acceptance and controls; not build-ready geometry|
|[Hostile mobs B (11–20)](Visual%20References/Mobs%20B.jpg)|10 hostile types|bestiary rows 11–20|
 
Talismans deliberately omitted from wearable sheets: invisible models, UI icon design only. The grouped icon atlas is the visual reference for inventory art. Use one optimized icon atlas, not heavyweight concept images in-game. Bosses retain current design references and assets; no new boss is introduced. The five region world maps already exist beside this doc.
 
## Production handoff
For each sheet: map callout to stable ID; write model/rig brief (silhouette, material palette, quantity, animation anchor points, attach sockets, hitboxes defined independently, attack tells), then implement using approved Roblox tools/owned assets, optimize and verify at mobile scale. Use image as reference not texture directly. Enemies need distinct gait/attack rig, audio cue and easily readable motion; share rig bones where applicable but no 20 recolors. Separate wing/mount/weapon geometry where needed. Armor and cosmetics are visual attachments with collision/query/touch off where appropriate; preserve actual combat traces. Capture render and test clipping at combat poses. Asset provenance tracked with file/creator/license; no copyrighted IP unless authorized. Grouped references keep source storage and context manageable; only generated individual production meshes/animations when actually implementing.
