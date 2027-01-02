# ELYNDRA — Phase 8 Dungeon Controls (Desktop & Mobile)

- **Interact (Portals, Pylons, Rotating Dials, Lore Tablet, Heart Core)**: Desktop `E` / Mobile contextual `Inspect [E]` pill button (`MobileControls`).
- **Movement / Dodge / Jump / Climb Bypass**: Existing `WASD` + `Ctrl`/`C` + `Space` + `F` (desktop) and Virtual Joystick + Action Medallions + Contextual `Climb [F]` pill (mobile).
- **Combat & Abilities**: Existing `LMB`/`J` Light, `Shift+LMB`/`K` Heavy, `Q` Block, `1/2/3` Skills, `X` Draw/Holster Sword.
- No duplicate HUD or competing touch buttons were added; all puzzle prompts reuse `MobileControls._interact_btn` cleanly above the action arc.
