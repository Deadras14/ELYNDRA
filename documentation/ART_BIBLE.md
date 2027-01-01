# ELYNDRA ART BIBLE

## Realistic Fantasy Art Direction

The visual style of Elyndra aims for realistic fantasy presentation, scaled for mobile hardware. The aesthetic balances believable naturalism with stylized fantasy elements — magic and ancient technology should feel powerful but grounded in the world's logic. The color palette varies by region but maintains overall cohesion through consistent lighting and material logic.

## Character Visual Language

### Protagonists
- **Adult male and female** — anatomically credible, not exaggerated
- Face rig supports expressive expressions without breaking topology
- Armor and clothing follow logical wear patterns and material properties
- Color coding by region/faction, not arbitrary

### Creature Design
- Original designs following functional morphology
- Anatomy serves the creature's role in the ecosystem
- No anthropomorphic shortcuts unless story-justified
- Texture detail follows where light interacts naturally

## Environment Visual Language

### Regions
Each region has a distinct visual identity while maintaining:
- Consistent material logic across the world
- Lighting that supports the mood without breaking readability
- Transition zones that blend between regions naturally

### Architecture
- Ancient guardian structures with weathered, aged appearance
- Modular building pieces that interlock logically
- Natural materials: stone, wood, thatch, metal — showing age and wear
- Integration with environment, not floating or disconnected

### Terrain
- Natural elevation variation, not flat expanses
- Soil, rock, and vegetation layers visible where erosion would expose them
- Drainage patterns, weathering, and regional soil color variation

## Original Creature Design

All creatures are original designs. Key principles:
- Form follows function — anatomy reflects role and habitat
- Consistent biological logic (if biology applies)
- Visual distinctiveness from existing IPs
- Texture and material details that support read at small scales

## Materials and Texture Standards

### PBR Material Pipeline
- **Base Color**: Natural variation, no procedural patterns unless story-justified
- **Metallic**: Follows real-world material logic (stone = low, metal = high)
- **Roughness**: Controls reflectivity, varies naturally across surfaces
- **Normal/GL Normal**: Micro-details that don't require geometry displacement
- **AO (Ambient Occlusion)**: Natural shadowing in creases and contacts
- **Height/Displacement**: Optional, used sparingly for key assets

### Texture Resolution
- Key props and characters: 2K (2048x2048) max for initial release
- Environment terrain: 1K (1024x1024) tiling textures
- Small props: 512x512 or less
- All textures power-of-2 for mobile GPU compatibility

### Texture Creation
- Hand-painted base where appropriate, supplemented by procedural where useful
- Consistent naming: `mat_name_color`, `mat_name_rough`, etc.
- UV unwrapping with minimal stretching, 0-1 space
- Texture sets exported without watermarks or creator marks

## Lighting and Color Direction

### Global Lighting
- Sun with directional light, moon as secondary light source
- Sky color gradient supporting time-of-day system
- Ambient color per region, supporting mood without flat lighting

### Region Lighting Themes
- **Forest regions**: Warm golden hour, filtered through canopy
- **Ancient temple regions**: Cool moonlight, dust motes,shafts through broken roofs
- **Coastal regions**: Bright overhead light, water reflection, sandy warm tones
- **Mountain regions**: Crisp cold light, snow reflection, golden sunset accents

### Color Script
Key emotional beats mapped to color palettes throughout the story journey, ensuring visual progression supports narrative pacing.

## Originality Requirements

All art must be original. Specific prohibitions:
- Do not copy Zelda art direction, character designs, creatures, or UI
- Do not borrow from existing IPs without explicit transformation
- All 3D models, materials, textures, rigs, and animations must be created from scratch
- Reference is allowed for anatomy, architecture styles, and natural forms — but final expression must be original
- No premade assets from packs, stores, or online repositories
- All source .blend files must be included in the project repository

The art direction supports gameplay: clarity of read, touch-friendly interaction areas, and performance within mobile constraints.
