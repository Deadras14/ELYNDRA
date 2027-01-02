@tool
extends Node3D
## Shared player for every effect: restarts each particle layer and plays the
## sound (an AudioStreamRandomizer picks one of the variants and a pitch).
## Instance the scene and it plays once, then frees itself.
##
## Looping effects (auras, beams, projectiles, status effects) have particle layers with
## one_shot off. They keep going until you call stop(); then the last particles fade
## and the node frees itself. Sound nodes: "Loop" runs until stop() and fades out,
## "Stop" plays on stop(), any other sound plays on play().
## A layer with metadata/delay (seconds) starts that long after play() (a cast's release).
## Delays and fades run on this node's own tweens, so the effect pauses with the game
## (set its process_mode to Always to keep it playing behind a pause menu).
##
## Detail tiers are separate scenes that all use this script: <name>.tscn (Standard),
## <name>_high.tscn (High) and <name>_extra_high.tscn (Extra High). Spawn the one you want.
## The High and Extra High scenes also hold real lights, driven by metadata/light on the light:
## {"energy", "fade"} flashes on play() and fades out over `fade` seconds; {"energy", "flicker"}
## stays on until stop(), dipping by up to `flicker` (0..1) of its energy.

@export var play_on_ready := true
@export var auto_free := true

const LAYER_STEP := 0.0001  # metres
const BENDS := ["extra_shock.gdshader", "glitch_warp.gdshader", "high_shimmer.gdshader", "void_lens.gdshader"]  # layers that only bend the picture behind them

var _stopped := true  # stop() does nothing before the first play()
var _tweens: Array[Tween] = []  # delays and fades of the last play() and stop(), ended when a pooled effect plays again


func _ready() -> void:
	for child in get_children():
		if child is CPUParticles3D and not child.emitting:
			# Until it first emits, Godot draws a new layer from memory nobody has written yet: stray shapes while it waits for its delay.
			# If you change a layer's amount in code, do it before add_child(), or they come back
			RenderingServer.multimesh_set_visible_instances(child.get_base(), 0)
	if Engine.is_editor_hint():  # @tool is only for the lines above: nothing plays and nothing is changed in the editor
		return
	var order := 0
	for child in get_children():
		if child is AudioStreamPlayer3D and child.name != &"Loop":
			child.max_polyphony = maxi(child.max_polyphony, 3)  # a pooled effect played again lets the last sound ring out
		elif child is CPUParticles3D or child is GPUParticles3D:
			# Of layers on one spot with one render priority, Godot draws the first one in the scene on top, but only while at most 16
			# see-through things are in view: then the order jumps. So each layer gets a place of its own, a hair behind the one before it.
			order += 1
			if child.sorting_offset == 0.0:  # an offset set in the scene stays
				child.sorting_offset = -order * LAYER_STEP
	if play_on_ready:
		play()


func play() -> void:
	_stopped = false  # a pooled effect (auto_free off) can play again after stop()
	_end_tweens()
	var longest := 0.0
	var loops := false
	var no_bend := _bend_is_black()
	for child in get_children():
		if child is GPUParticles3D or child is CPUParticles3D:
			if no_bend and _bends(child):
				if child.layers != 0:
					child.set_meta(&"bend_layers", child.layers)
				child.layers = 0  # on no visual layer, so not drawn, whoever starts it (some layers start on stop())
			elif child.has_meta(&"bend_layers"):  # a pooled effect, and Glow is off by now
				child.layers = child.get_meta(&"bend_layers")
				child.remove_meta(&"bend_layers")
			var wait: float = child.get_meta(&"delay", 0.0)  # a layer that starts part-way through (a cast's release)
			if wait > 0.0:
				_after(wait, child.restart)
			else:
				child.restart()
			longest = maxf(longest, wait + child.lifetime)
			loops = loops or not child.one_shot
		elif child is Light3D:
			var wait: float = child.get_meta(&"delay", 0.0)
			if wait > 0.0:
				child.hide()  # dark until its delay (a pooled effect played again mid-flash too)
				_after(wait, _light.bind(child), child)
			else:
				_light(child)
		elif child is AudioStreamPlayer3D and child.name != &"Stop":
			if child.has_meta(&"db"):  # stop() faded this loop out
				child.volume_db = child.get_meta(&"db")
				child.remove_meta(&"db")
			child.play()
	if auto_free and not loops:
		_after(longest + 1.5, queue_free)


## Ends the effect: no new particles, the loop sound fades out, the "Stop" sound plays,
## and the node frees itself once the last particles are gone.
func stop() -> void:
	if _stopped:
		return
	_stopped = true
	_end_tweens()  # layers and flashes still waiting for their delay never start
	var longest := 0.0
	for child in get_children():
		if child is GPUParticles3D or child is CPUParticles3D:
			child.emitting = false
			longest = maxf(longest, child.lifetime)
		elif child is Light3D:
			var out := create_tween()
			out.tween_property(child, "light_energy", 0.0, 0.3)
			out.tween_callback(child.hide)
			_tweens.append(out)
		elif child is AudioStreamPlayer3D and child.name == &"Stop":
			if child.is_inside_tree():  # a pool may take the effect out first and stop it then
				child.play()
		elif child is AudioStreamPlayer3D and child.name == &"Loop":
			child.set_meta(&"db", child.volume_db)  # play() turns it back up
			var fade := create_tween()
			fade.tween_property(child, "volume_db", child.volume_db - 40.0, 0.25)
			fade.tween_callback(child.stop)
			_tweens.append(fade)
	if auto_free:
		_after(longest + 1.5, queue_free)


## Godot 4.4 and 4.5.0 in the Compatibility renderer with Glow on hand a dark picture to every shader that reads the screen (4.5.1 mended it).
func _bend_is_black() -> bool:
	if Engine.get_version_info().hex >= 0x040501 or RenderingServer.get_current_rendering_method() != "gl_compatibility" or not is_inside_tree():
		return false
	var cam := get_viewport().get_camera_3d()
	var world := get_world_3d()
	var env: Environment = cam.environment if cam != null else null
	if env == null:
		env = world.environment if world.environment != null else world.fallback_environment
	return env != null and env.glow_enabled


func _bends(layer: Node) -> bool:
	var mesh: Mesh = layer.mesh if layer is CPUParticles3D else null
	var mat: ShaderMaterial = mesh.surface_get_material(0) as ShaderMaterial if mesh != null and mesh.get_surface_count() > 0 else null
	return mat != null and mat.shader != null and mat.shader.resource_path.get_file() in BENDS


func _light(light: Light3D) -> void:
	var s: Dictionary = light.get_meta(&"light", {})
	var energy: float = s.get("energy", 1.0)
	light.show()
	var tween := create_tween().bind_node(light)  # ends with the light when the game deletes it
	_tweens.append(tween)
	if s.has("fade"):  # a flash
		tween.tween_property(light, "light_energy", 0.0, s["fade"]).from(energy)
		tween.tween_callback(light.hide)  # an unlit light still costs a little to draw
	else:  # on until stop(), flickering: two sine waves that repeat every 2 s
		var dip: float = s.get("flicker", 0.0)
		tween.set_loops()
		tween.tween_method(func(a: float) -> void:
			light.light_energy = energy * (1.0 - dip * (0.5 + 0.5 * sin(a * 5.0) * sin(a * 13.0))), 0.0, TAU, 2.0)


func _after(seconds: float, callback: Callable, node: Node = self) -> void:  # cancelled when `node` is deleted
	var tween := create_tween().bind_node(node)
	tween.tween_callback(callback).set_delay(seconds)
	_tweens.append(tween)


func _end_tweens() -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()
