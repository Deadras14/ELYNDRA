# ELYNDRA — Phase 8 Puzzle Design

## Puzzle One: The Resonance Array (`resonance_array_puzzle.gd` + `resonance_node_interactable.gd`)
- **Location**: Resonance Chamber (West Wing).
- **Visual Clue**: Each of the 3 carved Blender 5.3.1 pylons (`HOLLOWLIGHT_RESONANCE_PYLON.glb`) displays **1**, **2**, or **3** golden horizontal bands around its plinth, reinforced by the nearby Lore Tablet (`I -> II -> III`).
- **States**: `DORMANT` (dim teal), `ACTIVE` (bright cyan), `ERROR` (amber pulse + `0.65s` auto-reset), `SOLVED` (steady emerald-gold).
- **Safety**: Accidental double-activation on an already active node is ignored; after 2 failed attempts an explicit hint displays in `CombatHUD`. Solving disables `AtriumNorthGate` collision and persists `hollowlight_puzzle1_solved`.

## Puzzle Two: The Seal Alignment (`seal_alignment_puzzle.gd` + `seal_dial_interactable.gd`)
- **Location**: Seal Chamber (North-West Wing).
- **Mechanism**: 3 rotating stone conduit dials (`HOLLOWLIGHT_SEAL_DIAL.glb`) positioned around a central `Ruin_Altar.glb` receiver. Each interaction smoothly rotates the turret by `+90°` (`0..3`) with a visible luminous Aether beam.
- **Feedback**: Misaligned beams glow soft blue; aligned beams pointing directly at the central altar glow bright emerald-teal (`Aligned` prompt + progress notification). When all 3 align, dials lock, `HeartChamberGate` opens, and `hollowlight_puzzle2_solved` persists.
