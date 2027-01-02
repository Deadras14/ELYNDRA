extends RefCounted
## Notes for the demo scene (demo/boss_demo.gd): the name on the button, the hint line and the warm-up times.
## The attack itself does not use this file.

const TITLE := "Executioner's Blade"
const HINT := "Get out of the ring before the big sword lands."
const ORDER := 1
const HIT_FEEDBACK := [0.06, 0.26]   # demo only, [freeze s, camera shake m] - one giant blade dropping from above: the heaviest single impact
const WARM_TIMES := [0.0, 0.4, 0.9, 1.2, 1.4, 1.7, 2.2, 2.6, 2.78, 2.85, 2.95, 3.1, 3.3, 3.6]
