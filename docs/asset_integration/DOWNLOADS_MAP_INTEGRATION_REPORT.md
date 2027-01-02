# ELYNDRA — Downloads Cartography Integration & World Map Report

**Date:** 2027-01-02  
**Engine:** Godot `4.8.stable.official.6b1d9928d`  
**Source Folder Audited (Read-Only):** `~/Downloads/`

---

## 1. Downloads Asset Inventory & License Audit

| Archive in `~/Downloads/` | Size | Creator / License | Godot 4.8 Compat | Integration Status |
| --- | --- | --- | --- | --- |
| `Fantasy Map Assets LITE 230713.zip` | `158.4 MB` | Deface Games — Free commercial use, no attribution required | PNG (`512px–4K`) — Compatible; PSD sources excluded from runtime | **Integrated** (composited `base-paper-2.png`, `topography1.png`, `mount1..6.png`, `trees-black/*`, `compass.png` into mobile-optimized `1024×1024` `verdant_reach_atlas.png`) |
| `Map-and-Quest-Markers-Free-Sampler.zip` | `1.27 MB` | AkaliOnly — Free commercial use, no royalties | PNG (`64/128/256px`) & SVG — Compatible | **Integrated** (`12` `128px` transparent PNG markers in `assets/ui/world_map/markers/`, live in World Map & Minimap) |
| `cartographypack.zip` | `4.20 MB` | Kenney — CC0 Public Domain | PNG (`Default` & `Retina`) — Compatible | **Integrated** (`9` cartography icons in `assets/ui/world_map/cartography/`, composited into atlas & available for landmarks) |
| `54-fantasy-map-icons-free-demo.zip` | `606 KB` | Antahonist — Free commercial use | PNG (`64px` & `256px`) — Compatible | **Integrated** (`pine_forest`, `grand_castle`, `village_huts` staged in `assets/ui/world_map/cartography/`) |

### Excluded / Unused Assets
- `Fantasy Map Assets LITE 230713/PSD Sources/*.psd`, `Readme Lite.docx`, `Readme.pdf`, and raw `3840×2160` 4K paper PNGs were **excluded** from the Godot runtime project to keep Android/iOS APK/IPA size and texture memory lean (`verdant_reach_atlas.png` is `1024×1024`, `1.2 MB`).
- Duplicate `64px` / `256px` and `tiles/` variants of the AkaliOnly markers were omitted in favor of clean `128px` transparent `no-tile/` PNGs.
- Original licenses preserved in `assets/ui/world_map/licenses/`.

---

## 2. Exact 3D World ↔ Map Coordinate Mapping

- **Region:** `The Verdant Reach` (`scenes/world/verdant_reach.tscn`)
- **3D Bounds:** `X ∈ [-48.0, +48.0]`, `Z ∈ [-48.0, +48.0]` (`96m × 96m`)
- **UV Formula:** `u = (world_x + 48.0) / 96.0`, `v = (world_z + 48.0) / 96.0`
- **Atlas Generator:** `scripts/dev/compose_verdant_atlas.py` draws Whispering Brook (`x = -14 + sin(z * 0.10) * 2.2`), Ancient Stone Trail (`x = sin(z * 0.12) * 1.6`), and all 6 verified locations at exact world coordinates.
- **Fog of War & Persistence:** Stored per-character in `CharacterStore` (`world_progress.discovered_locations` & `world_progress.unlocked_waystones`, persisted to `user://elyndra_characters.json`). Undiscovered landmarks are veiled in fog and excluded from the Discovered Locations list until physically explored.
