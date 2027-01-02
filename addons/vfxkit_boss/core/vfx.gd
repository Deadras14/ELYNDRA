class_name VFXBoss
extends RefCounted
## Code entry: VFXBoss.play(&"thunder_strike", pos) returns the VfxBossEffect. No plugin or autoload needed.

const MODERN := VfxBossStyle.Preset.MODERN
const TOON := VfxBossStyle.Preset.TOON
const PSX := VfxBossStyle.Preset.PSX
const MANAGER_NAME := "VfxBossKitManager"
## Version of core/. The free sample and the full pack ship the same core; the full pack is never older.
const CORE_VERSION := "1.1.0"

static var active_style: VfxBossStyle = VfxBossStyle.make(MODERN)
static var _mgr: VfxBossManager

static func set_style(p: int) -> void:
	active_style.preset = p

static func play(id: StringName, pos: Vector3, parent: Node = null) -> VfxBossEffect:
	return _manager().play(id, pos, parent)

## A boss attack aimed at the player: VFXBoss.cast(&"guillotine_crown", boss.global_position, player).
## boss_pos = a point on the ground. target_pos is set to where the player stands now and player is filled in, so the
## attack judges the strike itself: connect resolved(outcome, pos) and compare with VfxBossAttack.Outcome.HIT.
static func cast(id: StringName, boss_pos: Vector3, player: Node3D, parent: Node = null) -> VfxBossAttack:
	return _manager().play(id, boss_pos, parent, player) as VfxBossAttack

## Call it once behind your loading screen, after the level is in the tree: await VFXBoss.warm_up()
## The first cast of an attack has to read its files and build its shaders, which shows as a short stop (longer in a
## browser). This does that work ahead: every attack is loaded and drawn once in a small viewport that is never shown.
## Nothing appears in the game, no signal is sent, nothing is judged and no camera moves. The work is spread over
## frames; progress(done: int, total: int) is called as it goes, for a loading bar. ids = [] means every installed
## attack, or name the ones the level uses: VFXBoss.warm_up([&"guillotine_crown"]).
## A second call for the same attacks returns at once.
static func warm_up(ids: Array = [], progress := Callable()) -> Variant:
	return _manager().warm_up(ids, progress)

## The helper node under the root. It is added at the end of the frame: the root may be busy adding a scene right now
## (a first call from _ready() at game start), and the manager does not need to be in the tree to start an effect.
static func _manager() -> VfxBossManager:
	if is_instance_valid(_mgr) and not _mgr.is_queued_for_deletion():
		return _mgr
	var root := (Engine.get_main_loop() as SceneTree).root
	_mgr = root.get_node_or_null(MANAGER_NAME) as VfxBossManager
	if _mgr == null:
		_mgr = VfxBossManager.new()
		_mgr.name = MANAGER_NAME
		root.add_child.call_deferred(_mgr)
	return _mgr
