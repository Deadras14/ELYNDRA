# ELYNDRA — Asset Import Report

All compatible packs were staged into `_asset_staging/`, inspected, cleaned of `.import`/`.uid`/`.DS_Store` artifacts, installed into `assets/`, and imported via `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/emerson/development/ELYNDRA --import` (exit code `0`, 0 errors).

- **Mossback Ruins CC0**: 46 files → `assets/models/ruins/mossback_ruins/` (16 modular `MR_*.gltf` pieces + textures) and source `assets/source/environments/mossback_ruins/Mossback_Ruins.blend`.
- **Anime Slash & Impact VFX Lite**: 24 files → `assets/vfx/slash_hit_lite/` (`SlashLiteVfx.tscn`, `ImpactLiteVfx.tscn`, shaders, meshes, textures; relative references preserved).
- **Elemental Spells VFX + SFX Sampler**: 54 files → `assets/vfx/elemental_spells/` (`fireball.tscn`, `ice_impact.tscn`, `ice_spikes.tscn`, `fire_aura.tscn`, `lightning_cast.tscn`, `lightning_strike.tscn`, 30 WAV SFX; 21 files had `res://fx/` cleanly rewritten to `res://assets/vfx/elemental_spells/`).
- **Stylized Grass Meshes & Shader**: `assets/models/vegetation/stylized_grass/` (`grass.glb`, `grass2.glb`, `stylized_grass.gdshader`).
- **Stylized Water CC0**: `assets/shaders/water/stylized_water_cc0/` (`stylized_water.gdshader`, `water_normal_a.png`, `water_normal_b.png`).
- **BoTW Toon Shader**: `assets/source/shaders/botw_toon/` (Godot 3 `.shader` reference only; runtime uses Godot 4.8 `shaders/stylized/elyndra_toon.gdshader`).
- Staging folder `_asset_staging/` was removed after clean import.
