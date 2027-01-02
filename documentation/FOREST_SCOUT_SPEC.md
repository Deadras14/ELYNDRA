# ELYNDRA — Forest Scout Design & Technical Specification (Phase 4B-1)

**Asset Name**: Forest Scout (`FOREST_SCOUT`)  
**Engine**: Godot 4.8 | **3D Authoring**: Blender 5.3.1 | **Targets**: Android & iOS (Offline Single-Player)  
**Authoring Pipeline**: Procedural Blender 5.3.1 Python script (`blender/scripts/enemies/build_forest_scout.py`) — zero external downloads.

## 1. Visual Design & Silhouette
- **Role**: Nimble woodland sentinel/scout patrolling the Forgotten Forest.
- **Silhouette**: Lean, slightly forward-hunched humanoid guardian (~1.88 m tall) with clear limb separation for mobile screen readability:
  - Peaked, multi-layered hooded cowl with trailing mantle and tattered moss cloak skirt.
  - Carved pale-wood spirit mask recessed inside the dark hood, pierced by two glowing amber eye slits.
  - Broad layered moss shoulder mantle and asymmetrical back leaf crest for unmistakable silhouette at gameplay distance.
  - Tapered bark-core torso bound by a dark root harness belt and a small glowing amber charm.
  - Articulated branch-bark limbs with forearm moss wraps, sculpted hands, and flat-soled root-wrapped boots grounded at `Y = 0.0`.
  - Gnarled oak spear tipped with a faceted knapped-stone leaf blade and vine lashings.
- **Content Standard**: Stylized fantasy woodland creature; no gore, no graphic injury detail, fully original design consistent with `documentation/ART_BIBLE.md`.

## 2. Palette & Materials (4 Material Slots, Mobile-Friendly)
| Material | Texture | Roughness | Purpose |
| --- | --- | --- | --- |
| `Mat_Scout_Bark` | `tex_scout_bark_512.png` (`512×512` sRGB, packed/embedded) | `0.86` | Bark torso, upper limbs, legs, boots, spear shaft |
| `Mat_Scout_MossCloak` | `tex_scout_moss_512.png` (`512×512` sRGB, packed/embedded) | `0.90` | Hooded cowl, cloak skirt, shoulder mantle, back leaf crest, wraps |
| `Mat_Scout_MaskStone` | `tex_scout_mask_512.png` (`512×512` sRGB, packed/embedded) | `0.62` | Carved birch-wood spirit mask, faceted stone spear blade |
| `Mat_Scout_AmberEmissive` | Solid emissive (`#ff9c1a`, strength `3.6`) | `0.25` | Eye slits & belt charm accent |

Godot's `EnemyBase._apply_toon_materials()` applies `DIFFUSE_TOON` / `SPECULAR_TOON` on duplicated `StandardMaterial3D` instances while preserving all embedded albedo textures and emission settings.

## 3. Scale, Origin & Orientation
- **Height**: ~1.88 m (consistent with ~1.6–2.0 m protagonist scale).
- **Origin / Pivot**: `(0, 0, 0)` at center between both boot soles (`Y = 0.0` in Godot, `Z = 0.0` in Blender).
- **Facing**: Blender `-Y` forward → Godot `+Z` forward after glTF `+Y Up` export (matches `EnemyBase.face_position()` using `atan2(to_target.x, to_target.z)`).

## 4. Budgets (Target vs. Measured)
| Metric | Mobile Budget | Baseline (Phase 4B) | Upgraded (Phase 4B-1) |
| --- | --- | --- | --- |
| Triangles | ≤ 5,000 | 764 | **2,392** (`1,273` verts, `35` mesh parts, `35/35` UVs) |
| Material Slots | ≤ 6 | 7 | **4** |
| Textures | ≤ 1024×1024 PO2 | 0 (flat color) | **3 × `512×512` PNG** (packed/embedded) |
| Bones | ≤ 24 | 13 | **13** |
| Animations | 8 required | 7 (missing Alert) | **8** |
| GLB Size | ≤ 2 MB | 141.5 KB | **655.1 KB** |
| Grounded Boot `min_y` | `0.0 ± 0.03 m` | — | **`0.0000 m`** |
| Height | `1.75–2.15 m` | — | **`1.973 m`** (incl. antlers/hood tip) |

## 5. Rig Hierarchy (13 Bones)
```text
Root
└── Hips
    ├── Spine
    │   ├── Head
    │   ├── UpperArm.L
    │   │   └── LowerArm.L
    │   └── UpperArm.R
    │       └── LowerArm.R
    │           └── Weapon
    ├── UpperLeg.L
    │   └── LowerLeg.L
    └── UpperLeg.R
        └── LowerLeg.R
```

## 6. Animation Library (30 FPS, In-Place)
All locomotion clips keep `Root` locked at `(0, 0, 0)` (verified `0.0000 m` XZ drift in Godot; movement is driven by Godot `CharacterBody3D.move_and_slide()`).

| Godot Clip Name | Phase 4B-1 Role | Frame Range | Godot Length | Loop | Root Motion |
| --- | --- | --- | --- | --- | --- |
| `ANIM_IDLE` | `FS_Idle` | 1–49 | `1.63 s` | `LOOP_LINEAR` | In-place |
| `ANIM_PATROL` | `FS_Walk` | 1–33 | `1.10 s` | `LOOP_LINEAR` | In-place |
| `ANIM_CHASE` | `FS_Run` | 1–21 | `0.70 s` | `LOOP_LINEAR` | In-place |
| `ANIM_ALERT` | `FS_Alert` | 1–22 | `0.73 s` | `LOOP_NONE` | In-place |
| `ANIM_TELEGRAPH` | `FS_Attack_Telegraph` | 1–19 | `0.63 s` | `LOOP_NONE` | In-place |
| `ANIM_ATTACK` | `FS_Attack` | 1–16 | `0.53 s` | `LOOP_NONE` | In-place |
| `ANIM_HURT` | `FS_Hurt` | 1–12 | `0.40 s` | `LOOP_NONE` | In-place |
| `ANIM_DEFEATED` | `FS_Defeated` | 1–28 | `0.93 s` | `LOOP_NONE` | In-place |

## 7. Godot Integration & Preview Evidence
- **Blender Source**: `blender/enemies/forest_scout/FOREST_SCOUT.blend`
- **GLB Export**: `assets/enemies/forest_scout/FOREST_SCOUT.glb`
- **Enemy Scene**: `scenes/enemies/forest_scout.tscn` (`CharacterBody3D` + `combat/enemies/enemy_base.gd`)
- **Preview Scene**: `scenes/enemies/forest_scout_preview.tscn` (`scripts/enemies/forest_scout_preview.gd`, no AI required)
- **Automated Test**: `tests/enemies/test_forest_scout_asset.gd` — **PASS (0 failure(s))**
- **Studio QA Renders**: `assets/enemies/forest_scout/previews/forest_scout_{front,side,back,face_closeup}.png`
