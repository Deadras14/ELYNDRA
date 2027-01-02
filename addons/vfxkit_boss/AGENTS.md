# VFXKit: Boss Arsenal v1.0.3 - guide for AI coding agents

`res://addons/vfxkit_boss/` is a Godot 4 add-on with dodgeable 3D boss attacks. Each attack draws its warning and its strike, tests whether the player was hit, and tells the game the result. Read this page before you write code that uses it. It covers normal use, and its examples were run word for word in Godot 4.3 and 4.8, so you don't need to read the scripts of the pack first.

- GDScript, Godot 4.3 to 4.8. There is no plugin to enable and no autoload to add: `VFXBoss` and `VfxBossAttack` are global classes.
- The full pack has six attacks, the free sample has one (`guillotine_crown`). An attack is installed if it has a folder in `addons/vfxkit_boss/effects/`.
- The attacks don't decide when to attack, deal no damage, play no sound, and don't move the boss, the player or the camera. Use what the game already has for that, and call it from the signals below.
- They need a 3D scene with flat ground under the attack. One unit is one metre. They are balanced for a player who runs 5 m/s.

## Rules

1. **Start an attack with `VFXBoss.cast(id, boss_pos, player, parent = null)`.** It makes the node, aims it at where the player stands now (it does not follow the player afterwards; only `wheel_of_condemnation` keeps turning toward the player until 2.40 s), starts it, returns it (a `VfxBossAttack`, which is a `Node3D`) and frees it at the end. Don't instance the `.tscn` files and don't free the node yourself.
2. **`boss_pos` is a point on the floor, in world space**: the feet of the boss.
3. **Don't write a hit test.** The attack tests the player's `global_position` itself and sends `resolved(outcome, pos)` once. Deal damage there, and only for `VfxBossAttack.Outcome.HIT`.
4. **Leave `parent` empty.** Under a boss that moves, the attack and its hit area would move along.
5. **Let one attack end before the next one starts**: wait for `finished`. It always comes, also when the player died in the meantime (then `resolved` doesn't).
6. **The node is gone after its end.** Test `is_instance_valid(fx)` before you use a stored one.
7. **Don't edit or move anything in `addons/vfxkit_boss/`.** Put new code in the game's own scripts. An update replaces the folder.

## Attacks

| id | Name | Strike (s) | Length (s) | How the player gets out | What your code has to add |
|---|---|---|---|---|---|
| `guillotine_crown` | Executioner's Blade | 2.77 | 3.97 | Run out of the 5.3 m ring of swords. | nothing |
| `traitor_spear_wall` | Traitor's Spear Wall | 2.80 | 3.80 | Run out through the gap, open from 1.60 to 2.80 s: `COUNTER`. | The wall is no physics body: stop the player with `is_blocked()`. |
| `iron_fist` | Tyrant's Iron Fist | 3.30 | 4.30 | Strike the red core three times while it is open, 0.90 to 2.20 s: `COUNTER`. Or get 5 m away from the fist. | Report each strike with `notify_player_action(&"core_hit")`. |
| `siege_bow` | Eclipse Siege Bow | 2.95, 3.45, 4.75 | 5.90 | Stand behind one of the two shields at 2.95 and 3.45 s. The second volley breaks that shield: be behind the other one at 4.75 s. | nothing |
| `funeral_chain` | Funeral Chains | 2.30 to 2.86, then 4.60 | 6.60 | Into the clear middle of the band, then out of the circle that appears there. | nothing |
| `wheel_of_condemnation` | Wheel of Condemnation | 3.48 to 5.46 | 7.68 | Step off the lane, then away from the side the wheel falls to. | nothing; it lies still from 5.46 to 6.86 s (`is_stuck()`), a good time to hit back |

## Results and signals

`resolved(outcome: int, pos: Vector3)`: compare `outcome` with `VfxBossAttack.Outcome`:

| Value | Meaning |
|---|---|
| `HIT` | The player was in the danger area. |
| `DODGED` | The player got out. |
| `COUNTER` | The player used the attack's own way out, and it turns on the boss. Stagger or hurt the boss. Only Spear Wall and Iron Fist send it. |
| `EARLY_OUT` | The player had already left when the attack committed (Spear Wall). |

| Other signals | When |
|---|---|
| `telegraph_started`, `danger_started` | The warning appears; the time to get out starts. |
| `strike(pos: Vector3)` | The blow lands, whether it hits or not. For camera shake. |
| `sfx_cue(cue: StringName, pos: Vector3)` | A moment that wants a sound, with its place. The pack has no audio. |
| `finished` | The end. The node frees itself right after. |

## Recipes

Each example is the body of a script that extends `Node3D`; the Spear Wall one has its own first line, `extends CharacterBody3D`. They run as they are; the `print` lines are where the game's own code goes.

### A boss that attacks

```gdscript
@export var player: Node3D
var attack: VfxBossAttack                       # the running one, for the player's code

func fight() -> void:
	while is_instance_valid(player):
		attack = VFXBoss.cast(&"guillotine_crown", global_position, player)
		attack.resolved.connect(_on_resolved)
		await attack.finished
		await get_tree().create_timer(1.5).timeout

func _on_resolved(outcome: int, _pos: Vector3) -> void:
	match outcome:
		VfxBossAttack.Outcome.HIT:
			print("hit")                            # hurt the player here
		VfxBossAttack.Outcome.COUNTER:
			print("counter")                        # stagger or hurt the boss here
```

### Spear Wall: the player can't walk through the wall

In the player's movement. `attack` is the node that `cast` returned; store it in a variable, don't pass it as an argument (a freed node can't be passed to a typed argument).

```gdscript
extends CharacterBody3D                         # the player

var attack: VfxBossAttack                       # the running one: attack = VFXBoss.cast(...)

func move_with_wall() -> void:
	var before := global_position
	move_and_slide()
	if is_instance_valid(attack) and attack.has_method("is_blocked") and attack.is_blocked(before, global_position):
		global_position = before
```

### Iron Fist: the player strikes the core

In the player's attack, at the moment the blow lands. Strikes outside the open time don't count, so the only test you need is the reach.

```gdscript
var attack: VfxBossAttack                       # the running one: attack = VFXBoss.cast(...)

func strike_core() -> void:
	if is_instance_valid(attack) and attack.has_method("is_core_open") and attack.is_core_open():
		if global_position.distance_to(attack.get_core_pos()) < 2.1:
			attack.notify_player_action(&"core_hit")
```

### Harder, easier, bigger

Set these right after `cast`:

```gdscript
func cast_custom(id: StringName, target: Node3D) -> VfxBossAttack:
	var fx := VFXBoss.cast(id, global_position, target)
	fx.hold_extra = 0.5                                                          # 0.5 s more warning
	fx.time_scale = 1.1                                                          # 10 % faster
	fx.size = 1.5                                                                # after a new size aim again:
	fx.target_pos = fx.to_local(target.global_position) * Vector3(1, 0, 1)
	if not fx.get_escape_report().ok:
		push_warning("%s can't be escaped with these settings" % id)
	return fx
```

- Without the `target_pos` line a new `size` moves the landing point away from the player.
- A bigger attack gives the same time for a longer way. Executioner's Blade at size 1.5 can't be escaped at 5 m/s without about 0.3 s of `hold_extra`. `get_escape_report()` tells you for any setting: `{ window, need, margin, ok, ... }`.
- If the player doesn't run 5 m/s, set `fx.assume_speed` before you ask for the report.

### No stop at the first cast

The first cast of an attack reads its files and builds its shaders: one long frame. Do it ahead, once, when the level is in the tree and the loading screen is still up. Nothing is shown and no signal is sent.

```gdscript
func _ready() -> void:
	await VFXBoss.warm_up()                         # every installed attack; or VFXBoss.warm_up([&"iron_fist"])
```

### Without a player: a cutscene or a test

```gdscript
func show_attack(id: StringName, spot: Vector3) -> void:
	var fx := VFXBoss.play(id, global_position) as VfxBossAttack
	fx.target_pos = fx.to_local(spot) * Vector3(1, 0, 1)      # where it lands
```

No `resolved` is sent. Ask `fx.contains_point(world_pos)` at `fx.get_strike_time()` if you need to know who stood in the area. That one question is the whole hit test only for `guillotine_crown`, `traitor_spear_wall` and `iron_fist`. `siege_bow`, `funeral_chain` and `wheel_of_condemnation` hit at more than one moment: use `cast()` with a player and `resolved` for them.

## Sound cues

| id | `sfx_cue` names in order |
|---|---|
| `guillotine_crown` | `outer_hit` (6 times), `exec_appear`, `cage_close`, `exec_lift`, `exec_hit`, `collapse`, `dissolve` |
| `traitor_spear_wall` | `tips_poke`, `wall_rise`, `wall_set`, `traitor_rattle`, `traitor_flip`, `gap_open`, `wall_lean`, `gate_slam` (hit), `field_strike`, `dissolve`; after a counter `traitor_launch`, `counter_hit` |
| `iron_fist` | `core_ignite`, `plate_lock` (6 times), `fist_clench`, `fist_land`, `core_open`, `core_hit`, then `core_break`, `plates_burst`, `plate_drop` or `core_seal`, `mace_form`, `mace_set`, `mace_swing`, `mace_hit` or `mace_drag`; `dissolve` |
| `siege_bow` | `string_line`, `limb_unfold`, `string_draw`, `ring_charge`, `lock`, `limb_snap`, `string_whip`, `shield_plant` (twice), `bolts_load`, `volley_fire`, `bolts_land`, `shield_crack` (up to 3 times each), `shield_shatter` (with the second landing), then `bolt_hit` or `shield_break`, `body_drop`; `dissolve` |
| `funeral_chain` | `summon`, `tension`, `sweep`, `brake`, `wind`, `release`, `toll`, `collapse` |
| `wheel_of_condemnation` | `touchdown`, `shackle`, `unsheathe` (3 times), `lock`, `break`, `grind`, `shear`, `reap`, `condemn`, `dissolve` |

## Check your work

```
godot --headless --path . --import              # once after the folder was copied in, and after new files
godot --headless --path . --quit-after 600      # runs the main scene; look for SCRIPT ERROR
```

- `Identifier "VFXBoss" not declared`: the project was not imported yet. Run the first command.
- The hit test, the signals and the times work without a window, so a script can test both ends: a player who stands still gets `HIT`, one who leaves in time gets `DODGED`. To judge the picture, run the game in a window.
- To see the hit area in the game, set `fx.debug_hit_area = true`: red is danger, green is safe. Turn it off again.
- With `--headless`, Godot 4.3 prints `Parameter "m" is null` and 4.4.1 prints `Parameter "t" is null`. The engine does that by itself; ignore it.

## If something looks wrong

| What you see | Why |
|---|---|
| Nothing appears, and an error says `no attack with the id` | The attack is not installed (the error lists the ones that are), and `cast` returned `null`. |
| The warning floats or is hidden in the floor | `boss_pos` was not on the floor. |
| The player is never hit | `player` is a node that doesn't move, for example the parent of the moving body. Give `cast` the node that moves. |
| The player is hit at a place that looks clear | The attack has a moving `parent`, or `size` was set without aiming again. |
| The player walks through the spear wall | See the Spear Wall recipe. |
| Two attacks at once | The next `cast` didn't wait for `finished`. |

## License

The owner of this project has a license for the pack; the terms are in `LICENSE.txt` of the download. Don't put `addons/vfxkit_boss/` in a public repository, and don't copy its files into another asset pack, template or plugin.
