class_name VfxBossManager
extends Node
## Makes the effects for VFXBoss.play(): loads each effect scene once, then adds an instance under the given parent (or the
## current scene). A parent that is still setting up its children (a scene being loaded, a node in _ready() of a scene
## being loaded) cannot take a child yet: the effect is then added and started at the end of the frame instead.

const WARMUP := preload("res://addons/vfxkit_boss/core/vfx_warmup.gd")

var _scenes := {}
var _pending: Array = []   # [effect, parent, position, player] waiting for a busy parent
var _warmup: RefCounted

## See VFXBoss.warm_up.
func warm_up(ids: Array = [], progress := Callable()) -> Variant:
	if _warmup == null:
		_warmup = WARMUP.new()
	return _warmup.run(_scenes, ids, progress)

static func unknown_id(id: StringName) -> String:
	var names := PackedStringArray()
	for n in WARMUP.installed():
		names.append(String(n))
	return "VFXKit Boss: no attack with the id \"%s\". Installed: %s (one folder each in addons/vfxkit_boss/effects/)." % [id, ", ".join(names)]

func _exit_tree() -> void:
	_settle()
	if _warmup != null:
		_warmup.finish_read()

# Godot 4.4 and later build shader pipelines as low-priority tasks of the WorkerThreadPool. A game that closes while
# such tasks still wait in the queue never ends (Godot issue 126038; seen in 4.4.1 to 4.8). So when the manager leaves
# the tree, it waits for an empty task of its own: the queue is first come, first served, so when that task has run,
# everything queued before it has left the queue. The manager lives under the root, so it leaves the tree when the
# game closes; a manager freed with queue_free() during the game does not wait.
func _settle() -> void:
	if not is_queued_for_deletion():
		WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass))

## player = the cast() target: an attack is aimed at it and judges it (see VFXBoss.cast).
func play(id: StringName, pos: Vector3, parent: Node = null, player: Node3D = null) -> VfxBossEffect:
	var fx := _take(id)
	if fx == null:
		push_error(unknown_id(id) + " Nothing is played and null is returned.")
		return null
	var host: Node = parent
	if host == null:
		host = (Engine.get_main_loop() as SceneTree).current_scene
	if host == null:
		host = self
	if not host.is_inside_tree():
		# Parent outside the tree: the effect starts when the parent enters it.
		fx.autoplay = true
		fx.position = pos
		host.add_child(fx)
		_aim(fx, player)
	elif host.is_node_ready():
		_start(fx, host, pos, player)
	else:
		_pending.append([fx, host, pos, player])
		if _pending.size() == 1:
			_flush.call_deferred()
	return fx

func _start(fx: VfxBossEffect, host: Node, pos: Vector3, player: Node3D = null) -> void:
	host.add_child(fx)
	fx.global_position = pos
	_aim(fx, player)
	fx.play()

## cast(): the attack lands where the player stands now, on the ground height of the effect.
func _aim(fx: VfxBossEffect, player: Node3D) -> void:
	var atk := fx as VfxBossAttack
	if atk == null or not is_instance_valid(player):
		return
	atk.player = player
	if player.is_inside_tree():
		var at := (atk.global_transform if atk.is_inside_tree() else atk.transform).affine_inverse() * player.global_position
		atk.target_pos = Vector3(at.x, 0.0, at.z)

func _flush() -> void:
	var todo := _pending
	_pending = []
	for e in todo:
		var fx: VfxBossEffect = e[0]
		if not is_instance_valid(fx) or fx.is_queued_for_deletion():
			continue
		var host: Node = e[1]
		if not is_instance_valid(host) or host.is_queued_for_deletion() or not host.is_inside_tree():
			fx.free()   # the parent is gone: nothing to play under
		elif host.is_node_ready():
			_start(fx, host, e[2], e[3] if is_instance_valid(e[3]) else null)
		else:
			_pending.append(e)
	if not _pending.is_empty():
		(Engine.get_main_loop() as SceneTree).process_frame.connect(_flush, CONNECT_ONE_SHOT)

func _take(id: StringName) -> VfxBossEffect:
	var ps: PackedScene = _scenes.get(id)
	if ps == null:
		var path := VfxBossRegistry.path_of(id)
		if path.is_empty():
			return null
		ps = load(path)
		_scenes[id] = ps
	var fx := ps.instantiate() as VfxBossEffect
	fx.autoplay = false
	fx.finished.connect(fx.queue_free)
	return fx
