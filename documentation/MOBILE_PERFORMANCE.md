# ELYNDRA MOBILE PERFORMANCE

## Android/iOS Strategy

The game targets both Android and iOS mobile platforms with a single codebase using Godot 4.8's multi-platform export. The rendering and gameplay logic adapts to device capabilities.

### Device Tier Targeting
- **High-end**: Latest iPhone/Android flagship devices (2024+)
- **Mid-range**: Devices from 2021-2023 class
- **Low-end**: Devices from 2020 and earlier, budget Android phones

### Export Configuration
- Godot Android/iOS export preset with optimized settings
- Separate APK/IPA builds per tier or single universal build with quality settings
- ARM64 as primary architecture, ARMv7 as compatibility fallback

## Mobile Renderer and Compatibility Fallback

### Primary Renderer: GLES3
- Godot 4.8 default mobile renderer
- Features: HDR, PBR shading, environment reflections, fog, post-processing
- Supported on: Most modern Android (API 21+) and iOS devices

### Compatibility Fallback: GLES2
- For older devices without GLES3 support
- Reduced feature set:
  - No HDR
  - Simplified shading (no subsurface scattering)
  - Basic shadows (or none)
  - No bloom/glow post-processing
  - Lower resolution render targets
- User-selectable quality profile at game start

### Renderer Detection
```gdscript
# In project settings or startup script
var is_gles3 =RenderingServer.get_supports_extension("GL_EXT_color_buffer_float")
quality_profile = is_gles3 ? "high" : "low"
```

## LOD Policy

### Level of Detail Strategy
- **Characters**: 3 LODs (full, simplified, minimal)
  - Full: 20K-30K triangles, full materials
  - Simplified: 8K-12K triangles, baked lighting
  - Minimal: 2K-4K triangles, single color or simple shader
- **Environment props**: 2 LODs
  - Full: original detail
  - Simplified: 50% triangle count, reduced texture resolution
- **Terrain**: Tri-planar mapping + 2 LOD distance bands
- **Distance thresholds** configurable per-asset in Godot

### LOD Implementation
- Godot Trimesh LOD nodes or custom distance-based switching
- Fade transitions between LOD levels (100ms crossfade)
- No popping: gradual LOD blend or immediate switch with distance buffer

## Texture and Geometry Budgets (Initial Estimates)

### Texture Memory Budget
- **Total available**: ~256MB for textures on typical mobile devices
- **Character textures**: 
  - Protagonist: 2K base color + 2K normal + 2K AO = ~12MB (compressed)
  - Enemy variety: 1K textures, ~3MB each
- **Environment textures**:
  - Tilings (terrain, rock, wood): 512K each, many instances, ~10MB total
  - Unique props: 2K where critical, 1K otherwise, ~15MB total
- **UI textures**: 512K or less, ~5MB total
- **Buffer**: Leave 30-40MB headroom for unexpected needs

### Geometry Triangle Budget
- **Frame budget**: 16ms at 60fps, ~3000-5000 triangles per frame depending on shader complexity
- **Scene budget**: 
  - Visible triangles at any moment: ~15,000-20,000
  - With LODs active: ~8,000-12,000
- **Per-object limits**:
  - Main character: 8,000 triangles (full LOD), 2,000 (simplified)
  - Key props: 2,000-5,000 each
  - Environmental dressing: 500-1,000 each, many instances
- **Draw call budget**: < 30 draw calls per frame target

### Geometry Budget by Scene Type
| Scene Type | Target Triangles (with LODs) | Target Draw Calls |
|------------|------------------------------|-------------------|
| Open field | 8,000-12,000 | 15-25 |
| Forest area | 10,000-15,000 | 20-30 |
| Temple interior | 5,000-8,000 | 10-15 |
| Dungeon room | 3,000-5,000 | 8-12 |

## Draw-Call and Material Budgets

### Draw Call Optimization
- **Material instancing**: Share materials where possible, use texture arrays for variants
- **Mesh merging**: Static geometry merged by material region
- **GPU Instancing**: For large numbers of same-type objects (particles, small props)
- **atlas**: Texture atlases for character variants, UI elements

### Material Budget
- **Unique materials**: Aim < 50 across entire scene
- **Material instances**: Additional materials via shader parameters, not unique resources
- **Shader complexity**: Keep per-material complexity low; avoid per-floor conditionals in hot paths
- **Shared materials**: Protagonist and enemies may share material archetypes with color/tint variations

### Expected Material Count per Scene
- Open field: 8-12 unique materials
- Forest: 10-15 unique materials  
- Interior: 6-10 unique materials
- UI overlay: 3-5 materials (separate from 3D)

## Shadow, Foliage, Water and Particle Scalability

### Shadows
- **High**: Shadow mapping, soft PCF, 1024x1024 atlas
- **Medium**: Shadow mapping, lower resolution 512x512, harder edges
- **Low**: No dynamic shadows, baked shadows only
- **Mobile**: Limit to 1-2 shadow-casting lights max; use baked lighting for static scene

### Foliage
- **Alpha test trees**: billboard + trunk geometry, ~200 triangles each
- **Grass**: GPU-instanced, shader-controlled density and height
- **LOD**: trees have 2 LOD levels, fade at distance
- **Instance count**: 500-1000 foliage instances maximum at once
- **Wind**: simple sin-based animation, GPU-based when possible

### Water
- **High**: Reflective surface, basic refraction, simple waves
- **Medium**: Reflective only, still surface, basic effect
- **Low**: Flat colored plane, no reflection
- **Performance**: Water is optional disabled on low profile; planar reflection at 512x512 max

### Particles
- **GPU particles**: Godot GPUParticle3D, 1000 particles max active
- **Shader complexity**: Simple to medium, avoid per-particle complex lighting
- **Effects**: Magic spells, smoke, dust, fire
- **Budget**: 2-3 particle effects on screen simultaneously on low-end devices
- **Optimization**: Death by distance, render order optimization, texture atlases

## Profiling Checklist

### Before Each Build
- [ ] Profile on target device (not just emulator)
- [ ] Measure FPS in key scenes (open field, interior, combat)
- [ ] Check memory usage (texture memory, scene memory)
- [ ] Verify draw call count per scene
- [ ] Test quality profile switching

### Target Device Testing
- [ ] iPhone 15 Pro / high-end Android
- [ ] iPhone SE (2nd gen) / mid-range Android
- [ ] Android 6 / low-end device (GLES3 support check)
- [ ] Minimum supported iOS version
- [ ] Minimum supported Android API level

### Profiling Tools
- Godot built-in profiler (Accessibility -> Profiler)
- Xcode Instruments for iOS
- Android Studio Profiler for Android
- GPU trace: Mali GPU Trace, Adreno Profiler, or equivalent

### Key Metrics to Monitor
- FPS (target: 60fps minimum, 30fps acceptable on low-end)
- Triangle count per frame
- Draw calls per frame
- Texture memory usage
- GPU/CPU time per frame
- Particle count active
- Physics step time

## Device Testing Plan

### Physical Devices (Priority Order)
1. **iPhone 15 Pro** - Verify high-end performance, validate feature set
2. **iPhone SE (2nd gen)** - Verify low-end compatibility, GLES3 support
3. **Samsung Galaxy S24+** - High-end Android validation
4. **Samsung Galaxy A-series** - Mid-range Android validation
5. **Pixel 6a** - Mid-range Android reference
6. **Android 6 / older device** - Minimum compatibility check

### Testing Scenarios
- [ ] Game launch and first scene FPS
- [ ] 5-minute continuous play session
- [ ] Quality profile switch during gameplay
- [ ] Save/load cycle performance
- [ ] Scene transition (chunk load/unload)
- [ ] Combat encounter with effects active
- [ ] Menu navigation and UI interaction

### Success Criteria
- No crashes on any test device
- FPS > 40 on high-end, > 20 on mid-range, > 15 on low-end
- No memory leaks over 10-minute sessions
- Quality profile switching works without visual corruption
- Touch input responsive on all devices
