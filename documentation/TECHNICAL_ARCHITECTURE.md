# ELYNDRA TECHNICAL ARCHITECTURE

## Godot Scene and Script Architecture

### Scene Hierarchy
- **Root / World** - Contains the persistent world setup: main camera, lighting, environment ambient, and world script
- **Player** - Player character scene with animated sprite/3D model, camera pivot, input handler, and character controller
- **UI** - User interface nodes (HUD, inventory, dialogue, menus) anchored to root
- **Enemies** - Enemy scene instances with AI, combat, and death logic
- **NPCs** - NPC scene instances with dialogue and interaction logic
- **Level chunks** - Streaming/loaded region scenes instantiated as needed

### Script Architecture
- **Input abstraction** - Decouples input actions (move, jump, interact, etc.) from input sources (keyboard, controller, touch)
- **Character controller** - Handles movement, jumping, dodging, and combat inputs
- **Combat system** - Weapon swings, heavy attacks, blocking, hit reactions
- **World script** - Manages world state, streaming/chunk loading, save/load reference
- **UI controller** - Responds to game state changes and routes player input to UI

## Asset Import Conventions

### Godot Import Settings
- **Textures**: sRGB, compress with WebP or ASTC for mobile, max 2048x2048 for initial releases
- **Meshes/GLB**: Generate collision meshes, optimize, preserve animation
- **Materials**: Use StandardMaterial3D with PBR workflow
- **Animations**: Export as .glb or .mdd with root motion preservation

### Naming
- Use lowercase with underscores: `player_controller.gd`, `enemy_ai.gd`
- Scenes match class/function names where possible
- Asset names use PascalCase for readability in file lists

## Player and Character Architecture

### Player Scene Structure
```
/root/player (CharacterBody3D)
  - Camera3D (parented to pivot, 1.6m height)
  - Pivot (Empty node, follows movement)
  - Sprite3D or MeshInstance3D (the visual representation)
  - CollisionShape3D (for physics interaction)
  - Script (player_controller.gd)
  
/input_absorption (Area3D) - for UI interaction blocking

### Character Controller
- Processes input actions each physics frame
- Handles acceleration, max speed, acceleration/deceleration
- Jump mechanics with coyote time and jump buffering
- Dodge/roll with invincibility frames
- State machine: idle, run, jump, fall, dodge, attack

### Save/Load System
- Serializes player state: position, health, stamina, inventory, quest progress
- Uses JSON format with Godot's FileAccess
- Persistent across sessions, reset only for new game
- World state (opened doors, activated mechanisms) also saved

## World Streaming/Chunking Direction

### Chunk System
- World divided into square chunks (e.g., 50m x 50m)
- Chunks load/unload based on player distance (draw distance config)
- Each chunk scene contains: terrain, static objects, lightmaps, portal markers
- Chunks communicate through a WorldScript that manages visibility and persistence

### Loading Strategy
- Pre-load chunk metadata at startup
- Stream chunks asynchronously during gameplay
- Unload chunks when player is >2 chunk distances away
- Persistent chunks: player-safe areas, save points, story-critical zones

### Portal/Transition System
- "Trigger" areas within chunks that load target chunks
- Fade transitions between chunks
- Player position preserved across chunk boundaries

## Input Abstraction for Touch and Controller

### Input Actions (defined in project settings)
- UI_left, UI_right, UI_up, UI_down (D-pad/stick)
- UI_accept, UI_cancel, UI_menu
- MOVE, LOOK, JUMP, DODGE, ATTACK, HEAVY_ATTACK, BLOCK, INTERACT

### Input Map Configuration
- Keyboard keys: WASD, Arrow keys, Space, Shift, C, Enter
- Controller: Left stick, Right stick, A/B/X/Y, L1/R1, Share/Options
- Touch: On-screen joystick, buttons mapped to actions
- All actions documented in Input Map with multiple possible events per action

### Abstraction Layer
- Input map events converted to abstract action names in character scripts
- Character code references `INPUT.move`, `INPUT.look`, etc.
- No reference to specific key codes or button indices in gameplay code
- Touch UI sends the same abstract actions when visible

## Rendering Profiles

### Mobile Renderer Configuration
- **Primary**: GLES3 compatible forward rendering
- **Fallback**: GLES2 (Web/older mobile) with simplified shading
- **Quality settings** configurable via project settings or in-game menu

### Rendering Features by Profile
| Feature | High | Medium | Low |
|---------|------|--------|-----|
| Shadow mapping | PCF soft shadows | Low resolution | Disabled |
| Anti-aliasing | FXAA | None | None |
| Bloom | Enabled | Reduced radius | Disabled |
| Subsurface scattering | Enabled | Disabled | Disabled |
| Particle count | Unlimited | Reduced | Reduced |
| Texture resolution | Full | Half | Quarter |

### Compatibility Fallback
- Projects settings detect device capabilities at startup
- User can manually select quality profile
- Graceful degradation: features disabled rather than broken

## Test Strategy

### Unit Tests
- Input action mapping verification
- Save/load round-trip correctness
- Inventory system edge cases

### Integration Tests
- Scene loading/unloading transitions
- Chunk streaming behavior
- Combat basic attack cycle

### Platform Tests
- Android: launch, run, basic interaction
- iOS: launch, run, basic interaction
- Different device tier validation

### Visual Regression
- Screenshot comparison of key scenes
- Shader quality level comparison
