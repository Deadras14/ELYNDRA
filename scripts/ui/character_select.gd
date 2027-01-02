class_name CharacterSelectScene
extends Node3D

## ELYNDRA — Polished Fantasy 3D Character Selection & Creation Showcase.
## Features a sculpted Mossback Ruins sanctuary stage, natural studio 3-point lighting,
## smooth drag/touch/button hero rotation with UI hit-guard + Reset View,
## ornamental portrait roster cards, detailed stats + rarity-colored equipment panel,
## and full CharacterStore persistence.

const WORLD_SCENE_PATH := "res://scenes/world/verdant_reach.tscn"
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"
const HERO_MALE_PATH := "res://assets/characters/male/HERO_MALE_ANIMATED.glb"
const HERO_FEMALE_PATH := "res://assets/characters/female/HERO_FEMALE_ANIMATED.glb"
const LOGO_HEADER_PATH := "res://assets/ui/branding/elyndra_logo_charselect.png"
const HUD_EMBLEM_PATH := "res://assets/ui/branding/elyndra_hud_emblem.png"
const RUINS_DIR := "res://assets/models/ruins/mossback_ruins/"
const NATURE_DIR := "res://assets/environments/stylized_nature/"
const FOREST_DIR := "res://assets/environments/forgotten_forest/"
const GROUND_SHADER_PATH := "res://assets/shaders/forest_ground.gdshader"
const GRASS_MESH_PATH := "res://assets/models/vegetation/stylized_grass/grass.glb"
const GRASS_SHADER_PATH := "res://shaders/stylized/elyndra_grass.gdshader"
const ToonShaderApplier = preload("res://scripts/apply_toon_shader.gd")

const SLATE_BG := Color(0.06, 0.09, 0.12, 0.88)
const GOLD_BORDER := Color("#c8a86b")
const HP_GREEN := Color("#2ecc71")
const MP_BLUE := Color("#3498db")

var _noise_tex: NoiseTexture2D
var _preview_pivot: Node3D
var _preview_model: Node3D
var _preview_is_male: bool = true
var _male_ctrl: MaleHeroSelectionController
var _female_ctrl: FemaleHeroSelectionController
var _male_vfx: MaleHeroSelectionVFX
var _female_vfx: FemaleHeroSelectionVFX
var _male_presentation: MaleHeroSelectionPresentation
var _camera: Camera3D
var _selection_ring: MeshInstance3D
var _selection_ring_mat: StandardMaterial3D
var _selection_light: OmniLight3D
var _selection_particles: GPUParticles3D
var _select_sfx_player: AudioStreamPlayer
var _motes_mm: MultiMeshInstance3D
var _mote_origins: Array[Vector3] = []
var _mote_phases: Array[float] = []
var _time: float = 0.0

var _target_yaw: float = 0.0
var _target_cam_dist: float = 3.85
var _cam_dist: float = 3.85
var _dragging: bool = false
var _last_drag_x: float = 0.0

var _ui_layer: CanvasLayer
var _left_panel: PanelContainer
var _slot_list_box: VBoxContainer
var _create_btn: Button
var _delete_btn: Button
var _rot_row: HBoxContainer

var _detail_panel: PanelContainer
var _detail_name: Label
var _detail_meta: Label
var _detail_hp_bar: ProgressBar
var _detail_mp_bar: ProgressBar
var _detail_hp_lbl: Label
var _detail_mp_lbl: Label
var _detail_stats: Label
var _detail_weapon_lbl: Label
var _detail_armor_lbl: Label
var _detail_acc_lbl: Label
var _enter_world_btn: Button
var _empty_roster_panel: PanelContainer

var _create_panel: PanelContainer
var _create_name_input: LineEdit
var _create_is_male: bool = true
var _create_tint_name: String = "Classic"
var _male_btn: Button
var _female_btn: Button
var _tint_label: Label
var _tint_buttons: Dictionary = {}

var _confirm_delete_panel: PanelContainer
var _confirm_delete_label: Label
var _pending_delete_id: String = ""


func _ready() -> void:
	_init_noise()
	_build_3d_stage()
	_build_ui()
	_refresh_slot_list()
	_load_active_preview()


func _init_noise() -> void:
	var n := FastNoiseLite.new()
	n.seed = 88
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.048
	n.fractal_octaves = 3
	_noise_tex = NoiseTexture2D.new()
	_noise_tex.width = 256
	_noise_tex.height = 256
	_noise_tex.seamless = true
	_noise_tex.noise = n


func _process(delta: float) -> void:
	_time += delta
	if _preview_model != null and is_instance_valid(_preview_model):
		if _preview_is_male and _male_presentation != null:
			_male_presentation.update(delta)
		elif not _preview_is_male and _female_ctrl != null:
			_female_ctrl.update_preview(delta)
		_preview_model.position.x = 0.0
		_preview_model.position.z = 0.0
	if _preview_pivot != null:
		_preview_pivot.rotation.y = lerp_angle(_preview_pivot.rotation.y, _target_yaw, clampf(12.0 * delta, 0.0, 1.0))
	if _camera != null:
		_cam_dist = lerpf(_cam_dist, _target_cam_dist, clampf(10.0 * delta, 0.0, 1.0))
		var zoom_t: float = clampf((3.85 - _cam_dist) / 1.45, 0.0, 1.0)
		var cam_y: float = lerpf(1.40, 1.56, zoom_t)
		var look_y: float = lerpf(1.14, 1.42, zoom_t)
		_camera.position = Vector3(0.0, cam_y, _cam_dist)
		_camera.look_at(Vector3(0.0, look_y, 0.0), Vector3.UP)
	if _motes_mm != null and _motes_mm.multimesh != null:
		var mm: MultiMesh = _motes_mm.multimesh
		for i in range(_mote_origins.size()):
			var b: Vector3 = _mote_origins[i]
			var ph: float = _mote_phases[i]
			var p := Vector3(b.x + sin(_time * 0.55 + ph) * 0.35, b.y + sin(_time * 0.85 + ph) * 0.25, b.z + cos(_time * 0.45 + ph) * 0.35)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))


func _is_point_over_ui(pos: Vector2) -> bool:
	for panel in [_left_panel, _detail_panel, _create_panel, _confirm_delete_panel, _empty_roster_panel, _rot_row]:
		if panel != null and panel.visible and panel.get_global_rect().has_point(pos):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not _is_point_over_ui(mb.position):
				_dragging = true
				_last_drag_x = mb.position.x
			elif not mb.pressed:
				_dragging = false
		elif mb.pressed and not _is_point_over_ui(mb.position):
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_target_cam_dist = clampf(_target_cam_dist - 0.30, 2.40, 4.30)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_target_cam_dist = clampf(_target_cam_dist + 0.30, 2.40, 4.30)
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		_target_yaw += dx * 0.012
	elif event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed and not _is_point_over_ui(st.position):
			_dragging = true
			_last_drag_x = st.position.x
		elif not st.pressed:
			_dragging = false
	elif event is InputEventScreenDrag and _dragging:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_target_yaw += sd.relative.x * 0.012


func _build_3d_stage() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#2f6db8")
	sky_mat.sky_horizon_color = Color("#bddcf0")
	sky_mat.ground_bottom_color = Color("#2c462e")
	sky_mat.ground_horizon_color = Color("#8fb6a2")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#a8cee0")
	env.fog_depth_begin = 9.0
	env.fog_depth_end = 34.0
	env.fog_density = 0.007
	env.glow_enabled = true
	env.glow_intensity = 0.16
	env.glow_hdr_threshold = 1.25
	if DisplayServer.get_name() != "headless" and not OS.has_feature("mobile"):
		env.ssao_enabled = true
		env.ssao_radius = 0.75
		env.ssao_intensity = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Balanced 3-point studio lighting (key from front-left, soft cool fill front-right, gentle rim behind)
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("#ffe5c2")
	key_light.light_energy = 0.92
	key_light.shadow_enabled = true
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	key_light.shadow_blur = 1.35
	key_light.rotation_degrees = Vector3(-30.0, 28.0, 0.0)
	add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "CharacterFillLight"
	fill_light.light_color = Color("#b8d8f5")
	fill_light.light_energy = 0.36
	fill_light.omni_range = 6.5
	fill_light.position = Vector3(-2.1, 1.55, 2.2)
	add_child(fill_light)

	var rim_light := OmniLight3D.new()
	rim_light.light_color = Color("#5ce6dc")
	rim_light.light_energy = 1.15
	rim_light.omni_range = 7.0
	rim_light.position = Vector3(-1.8, 2.2, -2.6)
	add_child(rim_light)

	# Textured mossy forest ground
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(56.0, 56.0)
	floor_mi.mesh = plane
	var gmat := ShaderMaterial.new()
	gmat.shader = load(GROUND_SHADER_PATH) as Shader
	gmat.set_shader_parameter("noise_tex", _noise_tex)
	gmat.set_shader_parameter("path_half_width", 1.4)
	gmat.set_shader_parameter("trail_amp", 0.0)
	gmat.set_shader_parameter("water_level", -2.0)
	floor_mi.material_override = gmat
	add_child(floor_mi)

	# Stepped carved stone sanctuary platform (grounded cleanly at y=0)
	var ped_base := MeshInstance3D.new()
	var cyl1 := CylinderMesh.new()
	cyl1.top_radius = 1.55
	cyl1.bottom_radius = 1.72
	cyl1.height = 0.16
	cyl1.radial_segments = 16
	ped_base.mesh = cyl1
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.48, 0.47, 0.42)
	pmat.albedo_texture = _noise_tex
	pmat.uv1_scale = Vector3(2.5, 2.5, 2.5)
	pmat.roughness = 0.90
	ped_base.material_override = pmat
	ped_base.position = Vector3(0.0, 0.08, 0.0)
	add_child(ped_base)

	var ped_top := MeshInstance3D.new()
	var cyl2 := CylinderMesh.new()
	cyl2.top_radius = 1.18
	cyl2.bottom_radius = 1.30
	cyl2.height = 0.12
	cyl2.radial_segments = 16
	ped_top.mesh = cyl2
	ped_top.material_override = pmat
	ped_top.position = Vector3(0.0, 0.22, 0.0)
	add_child(ped_top)

	# Ancient sanctuary colonnade & forest backdrop (all grounded at y=0)
	_place_prop(RUINS_DIR + "MR_Gateway_Double.gltf", Vector3(0.0, 0.0, -5.6), 0.0, 0.78)
	_place_prop(RUINS_DIR + "MR_Column_Whole.gltf", Vector3(-3.8, 0.0, -3.8), 18.0, 0.85)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Tall.gltf", Vector3(3.8, 0.0, -3.6), -24.0, 0.85)
	_place_prop(RUINS_DIR + "MR_Column_Broken_Low.gltf", Vector3(-2.6, 0.0, -1.6), 40.0, 0.65)
	_place_prop(RUINS_DIR + "MR_Column_Drum.gltf", Vector3(2.5, 0.0, -1.4), -35.0, 0.70)
	_place_prop(FOREST_DIR + "rock_01.glb", Vector3(-4.5, 0.0, -1.0), 15.0, 1.05)
	_place_prop(FOREST_DIR + "rock_02.glb", Vector3(4.6, 0.0, -1.2), -25.0, 1.10)
	_place_prop(NATURE_DIR + "CommonTree_1.gltf", Vector3(-6.4, 0.0, -6.5), 15.0, 1.25)
	_place_prop(NATURE_DIR + "Pine_1.gltf", Vector3(6.6, 0.0, -6.8), -20.0, 1.28)
	_place_prop(NATURE_DIR + "CommonTree_3.gltf", Vector3(-1.8, 0.0, -11.5), 60.0, 1.32)
	_place_prop(NATURE_DIR + "TwistedTree_1.gltf", Vector3(4.0, 0.0, -11.0), -35.0, 1.18)

	_build_stage_grass()
	_build_stage_motes()
	_build_selection_vfx_and_sfx()

	_preview_pivot = Node3D.new()
	_preview_pivot.name = "HeroPreviewPivot"
	_preview_pivot.position = Vector3(0.0, 0.28, 0.0)
	add_child(_preview_pivot)

	_male_ctrl = MaleHeroSelectionController.new()
	_male_ctrl.name = "MaleHeroSelectionController"
	add_child(_male_ctrl)

	_female_ctrl = FemaleHeroSelectionController.new()
	_female_ctrl.name = "FemaleHeroSelectionController"
	add_child(_female_ctrl)

	_male_vfx = MaleHeroSelectionVFX.new()
	_male_vfx.name = "MALE_HERO_SELECTION_VFX"
	add_child(_male_vfx)

	_female_vfx = FemaleHeroSelectionVFX.new()
	_female_vfx.name = "FEMALE_HERO_SELECTION_VFX"
	add_child(_female_vfx)

	_female_ctrl.weapon_swing_started.connect(func() -> void:
		if _female_vfx != null:
			_female_vfx.set_weapon_trail_emitting(true)
	)
	_female_ctrl.weapon_swing_ended.connect(func() -> void:
		if _female_vfx != null:
			_female_vfx.set_weapon_trail_emitting(false)
	)

	_male_presentation = MaleHeroSelectionPresentation.new()
	_male_presentation.name = "MaleHeroSelectionPresentation"
	add_child(_male_presentation)
	_male_presentation.bind_controllers(_male_ctrl, _male_vfx)

	_camera = Camera3D.new()
	_camera.name = "CharacterStageCamera"
	_camera.fov = 40.0
	_camera.current = true
	_camera.position = Vector3(0.0, 1.40, 3.85)
	add_child(_camera)
	_camera.look_at(Vector3(0.0, 1.14, 0.0), Vector3.UP)


func _build_stage_grass() -> void:
	var gscene: PackedScene = load(GRASS_MESH_PATH) as PackedScene
	var gshader: Shader = load(GRASS_SHADER_PATH) as Shader
	if gscene == null or gshader == null:
		return
	var tmp: Node = gscene.instantiate()
	var gmesh: Mesh = _find_first_mesh(tmp)
	tmp.queue_free()
	if gmesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	var xforms: Array[Transform3D] = []
	for _i in range(140):
		var gx: float = rng.randf_range(-9.0, 9.0)
		var gz: float = rng.randf_range(-9.5, -0.6)
		if Vector2(gx, gz).length() < 3.15:
			continue
		var xz_s: float = rng.randf_range(0.58, 0.90)
		var y_s: float = rng.randf_range(0.34, 0.56)
		var gbasis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(xz_s, y_s, xz_s))
		xforms.append(Transform3D(gbasis, Vector3(gx, 0.0, gz)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = gmesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mat := ShaderMaterial.new()
	mat.shader = gshader
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_stage_motes() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 24
	var sph := SphereMesh.new()
	sph.radius = 0.032
	sph.height = 0.064
	mm.mesh = sph
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.95, 0.92, 0.68, 0.72)
	mmat.emission_enabled = true
	mmat.emission = Color(0.56, 0.94, 0.84)
	mmat.emission_energy_multiplier = 1.4
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 717
	for i in range(24):
		var o := Vector3(rng.randf_range(-3.5, 3.5), rng.randf_range(0.5, 3.0), rng.randf_range(-4.5, 0.5))
		_mote_origins.append(o)
		_mote_phases.append(rng.randf_range(0.0, TAU))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, o))
	_motes_mm = MultiMeshInstance3D.new()
	_motes_mm.multimesh = mm
	_motes_mm.material_override = mmat
	_motes_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes_mm)


func _build_selection_vfx_and_sfx() -> void:
	# Magical circular platform selection ring
	_selection_ring = MeshInstance3D.new()
	_selection_ring.name = "SelectionMagicRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.04
	torus.outer_radius = 1.24
	torus.rings = 24
	torus.ring_segments = 12
	_selection_ring.mesh = torus
	_selection_ring_mat = StandardMaterial3D.new()
	_selection_ring_mat.albedo_color = Color(0.95, 0.82, 0.42, 0.0)
	_selection_ring_mat.emission_enabled = true
	_selection_ring_mat.emission = Color(0.42, 0.94, 0.86)
	_selection_ring_mat.emission_energy_multiplier = 2.4
	_selection_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_selection_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection_ring.material_override = _selection_ring_mat
	_selection_ring.position = Vector3(0.0, 0.30, 0.0)
	_selection_ring.visible = false
	add_child(_selection_ring)

	# Warm golden selection light flash
	_selection_light = OmniLight3D.new()
	_selection_light.name = "SelectionFlashLight"
	_selection_light.light_color = Color("#ffd97d")
	_selection_light.light_energy = 0.0
	_selection_light.omni_range = 6.0
	_selection_light.position = Vector3(0.0, 1.4, 0.8)
	add_child(_selection_light)

	# Mobile-safe controlled magical particle burst (24 particles, one-shot)
	_selection_particles = GPUParticles3D.new()
	_selection_particles.name = "SelectionMagicParticles"
	_selection_particles.amount = 24
	_selection_particles.lifetime = 0.85
	_selection_particles.one_shot = true
	_selection_particles.explosiveness = 0.82
	_selection_particles.emitting = false
	_selection_particles.position = Vector3(0.0, 0.35, 0.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 1.15
	pm.emission_ring_inner_radius = 0.85
	pm.emission_ring_height = 0.12
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 18.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.0, -0.3, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.1
	pm.color = Color(0.98, 0.88, 0.50, 0.90)
	_selection_particles.process_material = pm
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.032
	pmesh.height = 0.064
	pmesh.radial_segments = 6
	pmesh.rings = 4
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.98, 0.90, 0.56, 0.9)
	pmat.emission_enabled = true
	pmat.emission = Color(0.45, 0.94, 0.86)
	pmat.emission_energy_multiplier = 2.0
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmesh.material = pmat
	_selection_particles.draw_pass_1 = pmesh
	add_child(_selection_particles)

	# Procedural crystalline selection chime SFX (auto-muted headless or when muted in settings)
	_select_sfx_player = AudioStreamPlayer.new()
	_select_sfx_player.name = "SelectionChimePlayer"
	_select_sfx_player.stream = _build_selection_chime_wav()
	_select_sfx_player.volume_db = -10.0
	add_child(_select_sfx_player)


func _build_selection_chime_wav() -> AudioStreamWAV:
	var sample_rate: int = 22050
	var dur: float = 0.32
	var count: int = int(float(sample_rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / float(sample_rate)
		var env_amp: float = exp(-t * 8.5) * minf(t * 45.0, 1.0)
		var sig: float = (sin(TAU * 523.25 * t) * 0.55 + sin(TAU * 783.99 * t) * 0.35 + sin(TAU * 1046.5 * t) * 0.20) * env_amp * 0.45
		var s16: int = clampi(int(sig * 32767.0), -32768, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func _trigger_selection_effects() -> void:
	if _selection_ring != null and _selection_ring_mat != null:
		_selection_ring.visible = true
		_selection_ring.scale = Vector3(0.75, 1.0, 0.75)
		_selection_ring_mat.albedo_color.a = 0.88
		var rtw: Tween = create_tween()
		rtw.set_parallel(true)
		rtw.tween_property(_selection_ring, "scale", Vector3(1.38, 1.0, 1.38), 0.65).set_ease(Tween.EASE_OUT)
		rtw.tween_property(_selection_ring_mat, "albedo_color:a", 0.0, 0.65)
		rtw.chain().tween_callback(func() -> void:
			if _selection_ring != null:
				_selection_ring.visible = false
		)
	if _selection_light != null:
		_selection_light.light_energy = 2.6
		var ltw: Tween = create_tween()
		ltw.tween_property(_selection_light, "light_energy", 0.0, 0.55).set_ease(Tween.EASE_OUT)
	if _selection_particles != null:
		_selection_particles.restart()
		_selection_particles.emitting = true
	if _detail_panel != null and _detail_panel.visible:
		_detail_panel.modulate = Color(1.0, 1.0, 1.0, 0.45)
		var dtw: Tween = create_tween()
		dtw.tween_property(_detail_panel, "modulate:a", 1.0, 0.25).set_ease(Tween.EASE_OUT)
	var store: CharacterProfileStore = _get_store()
	var is_muted: bool = store.audio_muted if store != null else false
	if _select_sfx_player != null and not is_muted and DisplayServer.get_name() != "headless":
		_select_sfx_player.play()


func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for c in node.get_children():
		var f: Mesh = _find_first_mesh(c)
		if f != null:
			return f
	return null


func _place_prop(path: String, pos: Vector3, yaw_deg: float, scl: float) -> void:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = Vector3.ONE * scl
	add_child(inst)


func _make_panel_style(border_col: Color = GOLD_BORDER, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SLATE_BG
	s.border_color = border_col
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14.0
	s.content_margin_right = 14.0
	s.content_margin_top = 12.0
	s.content_margin_bottom = 12.0
	return s


func _make_bar_style(fill_col: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill_col
	s.set_corner_radius_all(3)
	return s


func _make_button(btn_name: String, txt: String, primary: bool = false, danger: bool = false) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(0.0, 34.0 if primary else 30.0)
	btn.add_theme_font_size_override("font_size", 13 if primary else 11)
	btn.add_theme_color_override("font_color", Color("#fff8e4"))
	var st := StyleBoxFlat.new()
	if primary:
		st.bg_color = Color(0.14, 0.36, 0.25, 0.94)
		st.border_color = Color("#e8c878")
	elif danger:
		st.bg_color = Color(0.38, 0.12, 0.12, 0.88)
		st.border_color = Color("#e07a7a")
	else:
		st.bg_color = Color(0.10, 0.14, 0.18, 0.88)
		st.border_color = GOLD_BORDER
	st.set_border_width_all(2 if primary else 1)
	st.set_corner_radius_all(8)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = st.bg_color.lightened(0.14)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	return btn


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "CharacterSelectUI"
	add_child(_ui_layer)

	# Official Character Selection Logo Header
	var hdr_logo_tex: Texture2D = load(LOGO_HEADER_PATH) as Texture2D
	if hdr_logo_tex != null:
		var logo_hdr := TextureRect.new()
		logo_hdr.name = "CharSelectLogo"
		logo_hdr.texture = hdr_logo_tex
		logo_hdr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_hdr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_hdr.anchor_left = 0.5
		logo_hdr.anchor_right = 0.5
		logo_hdr.offset_left = -135.0
		logo_hdr.offset_right = 135.0
		logo_hdr.offset_top = 4.0
		logo_hdr.offset_bottom = 66.0
		logo_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui_layer.add_child(logo_hdr)

	# Left Panel: Character Roster Cards
	_left_panel = PanelContainer.new()
	_left_panel.name = "CharacterSlotsPanel"
	_left_panel.anchor_left = 0.0
	_left_panel.anchor_right = 0.0
	_left_panel.anchor_top = 0.5
	_left_panel.anchor_bottom = 0.5
	_left_panel.offset_left = 18.0
	_left_panel.offset_right = 272.0
	_left_panel.offset_top = -176.0
	_left_panel.offset_bottom = 176.0
	_left_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_ui_layer.add_child(_left_panel)

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 6)
	_left_panel.add_child(lvbox)

	var slots_hdr := Label.new()
	slots_hdr.text = "HERO ROSTER (MAX 4)"
	slots_hdr.add_theme_font_size_override("font_size", 11)
	slots_hdr.add_theme_color_override("font_color", GOLD_BORDER)
	lvbox.add_child(slots_hdr)

	_slot_list_box = VBoxContainer.new()
	_slot_list_box.name = "SlotListBox"
	_slot_list_box.add_theme_constant_override("separation", 6)
	_slot_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvbox.add_child(_slot_list_box)

	_create_btn = _make_button("CreateCharacterButton", "+ Create Character", true)
	_create_btn.pressed.connect(_open_create_mode)
	lvbox.add_child(_create_btn)

	_delete_btn = _make_button("DeleteCharacterButton", "Delete Selected", false, true)
	_delete_btn.pressed.connect(_request_delete_selected)
	lvbox.add_child(_delete_btn)

	var back_btn: Button = _make_button("BackToMenuButton", "← Main Menu")
	back_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH))
	lvbox.add_child(back_btn)

	# Bottom-Center Rotation, Zoom & Camera Reset Controls
	_rot_row = HBoxContainer.new()
	_rot_row.anchor_left = 0.5
	_rot_row.anchor_right = 0.5
	_rot_row.anchor_top = 1.0
	_rot_row.anchor_bottom = 1.0
	_rot_row.offset_left = -195.0
	_rot_row.offset_right = 195.0
	_rot_row.offset_top = -46.0
	_rot_row.offset_bottom = -14.0
	_rot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_rot_row.add_theme_constant_override("separation", 6)
	_ui_layer.add_child(_rot_row)

	var rot_l: Button = _make_button("RotateLeftButton", "◀")
	rot_l.custom_minimum_size = Vector2(44.0, 30.0)
	rot_l.pressed.connect(func() -> void: _target_yaw -= 0.65)
	_rot_row.add_child(rot_l)

	var zoom_in: Button = _make_button("ZoomInButton", "Zoom +")
	zoom_in.custom_minimum_size = Vector2(66.0, 30.0)
	zoom_in.pressed.connect(func() -> void: _target_cam_dist = clampf(_target_cam_dist - 0.45, 2.40, 4.30))
	_rot_row.add_child(zoom_in)

	var reset_rot: Button = _make_button("ResetRotationButton", "↺ Reset")
	reset_rot.custom_minimum_size = Vector2(70.0, 30.0)
	reset_rot.pressed.connect(func() -> void:
		_target_yaw = 0.0
		_target_cam_dist = 3.85
	)
	_rot_row.add_child(reset_rot)

	var zoom_out: Button = _make_button("ZoomOutButton", "Zoom −")
	zoom_out.custom_minimum_size = Vector2(66.0, 30.0)
	zoom_out.pressed.connect(func() -> void: _target_cam_dist = clampf(_target_cam_dist + 0.45, 2.40, 4.30))
	_rot_row.add_child(zoom_out)

	var rot_r: Button = _make_button("RotateRightButton", "▶")
	rot_r.custom_minimum_size = Vector2(44.0, 30.0)
	rot_r.pressed.connect(func() -> void: _target_yaw += 0.65)
	_rot_row.add_child(rot_r)

	# Right Panel: Redesigned Character Information & Rarity-Colored Equipment Panel
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "CharacterDetailPanel"
	_detail_panel.anchor_left = 1.0
	_detail_panel.anchor_right = 1.0
	_detail_panel.anchor_top = 0.5
	_detail_panel.anchor_bottom = 0.5
	_detail_panel.offset_left = -280.0
	_detail_panel.offset_right = -18.0
	_detail_panel.offset_top = -176.0
	_detail_panel.offset_bottom = 176.0
	_detail_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_ui_layer.add_child(_detail_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 6)
	_detail_panel.add_child(rvbox)

	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 18)
	_detail_name.add_theme_color_override("font_color", Color("#f6dc96"))
	rvbox.add_child(_detail_name)

	_detail_meta = Label.new()
	_detail_meta.add_theme_font_size_override("font_size", 11)
	_detail_meta.add_theme_color_override("font_color", Color("#8ff0b8"))
	rvbox.add_child(_detail_meta)

	# Visual HP & MP Bars
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.04, 0.06, 0.08, 0.92)
	bar_bg.set_corner_radius_all(3)

	_detail_hp_lbl = Label.new()
	_detail_hp_lbl.add_theme_font_size_override("font_size", 10)
	_detail_hp_lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 0.90))
	rvbox.add_child(_detail_hp_lbl)

	_detail_hp_bar = ProgressBar.new()
	_detail_hp_bar.custom_minimum_size = Vector2(0.0, 9.0)
	_detail_hp_bar.show_percentage = false
	_detail_hp_bar.max_value = 160.0
	_detail_hp_bar.add_theme_stylebox_override("background", bar_bg)
	_detail_hp_bar.add_theme_stylebox_override("fill", _make_bar_style(HP_GREEN))
	rvbox.add_child(_detail_hp_bar)

	_detail_mp_lbl = Label.new()
	_detail_mp_lbl.add_theme_font_size_override("font_size", 10)
	_detail_mp_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.98))
	rvbox.add_child(_detail_mp_lbl)

	_detail_mp_bar = ProgressBar.new()
	_detail_mp_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_detail_mp_bar.show_percentage = false
	_detail_mp_bar.max_value = 140.0
	_detail_mp_bar.add_theme_stylebox_override("background", bar_bg)
	_detail_mp_bar.add_theme_stylebox_override("fill", _make_bar_style(MP_BLUE))
	rvbox.add_child(_detail_mp_bar)

	_detail_stats = Label.new()
	_detail_stats.add_theme_font_size_override("font_size", 11)
	_detail_stats.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86))
	rvbox.add_child(_detail_stats)

	var gear_hdr := Label.new()
	gear_hdr.text = "EQUIPPED GEAR"
	gear_hdr.add_theme_font_size_override("font_size", 10)
	gear_hdr.add_theme_color_override("font_color", GOLD_BORDER)
	rvbox.add_child(gear_hdr)

	_detail_weapon_lbl = Label.new()
	_detail_weapon_lbl.add_theme_font_size_override("font_size", 11)
	rvbox.add_child(_detail_weapon_lbl)

	_detail_armor_lbl = Label.new()
	_detail_armor_lbl.add_theme_font_size_override("font_size", 11)
	rvbox.add_child(_detail_armor_lbl)

	_detail_acc_lbl = Label.new()
	_detail_acc_lbl.add_theme_font_size_override("font_size", 11)
	_detail_acc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvbox.add_child(_detail_acc_lbl)

	_enter_world_btn = _make_button("EnterWorldFromSelectBtn", "Enter World", true)
	_enter_world_btn.pressed.connect(_on_enter_world_pressed)
	rvbox.add_child(_enter_world_btn)

	_build_empty_roster_panel()
	_build_create_panel()
	_build_delete_confirm_modal()


func _build_empty_roster_panel() -> void:
	_empty_roster_panel = PanelContainer.new()
	_empty_roster_panel.name = "EmptyRosterPanel"
	_empty_roster_panel.anchor_left = 0.5
	_empty_roster_panel.anchor_right = 0.5
	_empty_roster_panel.anchor_top = 0.5
	_empty_roster_panel.anchor_bottom = 0.5
	_empty_roster_panel.offset_left = -175.0
	_empty_roster_panel.offset_right = 175.0
	_empty_roster_panel.offset_top = -95.0
	_empty_roster_panel.offset_bottom = 95.0
	_empty_roster_panel.visible = false
	_empty_roster_panel.add_theme_stylebox_override("panel", _make_panel_style(GOLD_BORDER, 14, 2))
	_ui_layer.add_child(_empty_roster_panel)

	var evbox := VBoxContainer.new()
	evbox.alignment = BoxContainer.ALIGNMENT_CENTER
	evbox.add_theme_constant_override("separation", 10)
	_empty_roster_panel.add_child(evbox)

	var title_l := Label.new()
	title_l.text = "No adventurers found"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_font_size_override("font_size", 18)
	title_l.add_theme_color_override("font_color", Color("#f6dc96"))
	evbox.add_child(title_l)

	var sub_l := Label.new()
	sub_l.text = "Your journey begins with a new hero."
	sub_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_l.add_theme_font_size_override("font_size", 12)
	sub_l.add_theme_color_override("font_color", Color(0.86, 0.90, 0.88))
	evbox.add_child(sub_l)

	var empty_create_btn: Button = _make_button("EmptyCreateCharacterBtn", "+ Create Character", true)
	empty_create_btn.custom_minimum_size = Vector2(210.0, 38.0)
	empty_create_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	empty_create_btn.pressed.connect(_open_create_mode)
	evbox.add_child(empty_create_btn)


func _on_enter_world_pressed() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or not store.has_valid_active_character():
		return
	LoadingScreen.transition_to(get_tree(), WORLD_SCENE_PATH, "The Verdant Reach")


func _build_create_panel() -> void:
	_create_panel = PanelContainer.new()
	_create_panel.name = "CharacterCreatePanel"
	_create_panel.anchor_left = 1.0
	_create_panel.anchor_right = 1.0
	_create_panel.anchor_top = 0.5
	_create_panel.anchor_bottom = 0.5
	_create_panel.offset_left = -280.0
	_create_panel.offset_right = -18.0
	_create_panel.offset_top = -176.0
	_create_panel.offset_bottom = 176.0
	_create_panel.visible = false
	_create_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#7cf29c"), 12, 2))
	_ui_layer.add_child(_create_panel)

	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 8)
	_create_panel.add_child(cvbox)

	var chdr := Label.new()
	chdr.text = "CREATE NEW WARDEN"
	chdr.add_theme_font_size_override("font_size", 14)
	chdr.add_theme_color_override("font_color", Color("#f6dc96"))
	cvbox.add_child(chdr)

	_create_name_input = LineEdit.new()
	_create_name_input.name = "CreateNameInput"
	_create_name_input.placeholder_text = "Enter Hero Name..."
	_create_name_input.max_length = 18
	cvbox.add_child(_create_name_input)

	var model_row := HBoxContainer.new()
	model_row.add_theme_constant_override("separation", 6)
	cvbox.add_child(model_row)

	_male_btn = _make_button("ModelMaleBtn", "Male Hero")
	_male_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_male_btn.pressed.connect(func() -> void:
		_create_is_male = true
		_refresh_create_highlights()
		_preview_hero_model(_create_is_male, _create_tint_name, true)
	)
	model_row.add_child(_male_btn)

	_female_btn = _make_button("ModelFemaleBtn", "Female Hero")
	_female_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_female_btn.pressed.connect(func() -> void:
		_create_is_male = false
		_refresh_create_highlights()
		_preview_hero_model(_create_is_male, _create_tint_name, true)
	)
	model_row.add_child(_female_btn)

	_tint_label = Label.new()
	_tint_label.text = "Outfit Style: Classic"
	_tint_label.add_theme_font_size_override("font_size", 11)
	_tint_label.add_theme_color_override("font_color", GOLD_BORDER)
	cvbox.add_child(_tint_label)

	var tint_grid := GridContainer.new()
	tint_grid.columns = 2
	tint_grid.add_theme_constant_override("h_separation", 5)
	tint_grid.add_theme_constant_override("v_separation", 5)
	cvbox.add_child(tint_grid)
	for t_key in CharacterProfileStore.OUTFIT_TINTS.keys():
		var tname: String = String(t_key)
		var tbtn: Button = _make_button("OutfitBtn_" + tname.replace(" ", "_"), tname)
		tbtn.custom_minimum_size = Vector2(0.0, 26.0)
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.add_theme_font_size_override("font_size", 10)
		tbtn.pressed.connect(func() -> void:
			_create_tint_name = tname
			_tint_label.text = "Outfit Style: %s" % tname
			_refresh_create_highlights()
			_preview_hero_model(_create_is_male, _create_tint_name, true)
		)
		tint_grid.add_child(tbtn)
		_tint_buttons[tname] = tbtn

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cvbox.add_child(spacer)

	var confirm_create: Button = _make_button("ConfirmCreateButton", "Create Hero", true)
	confirm_create.pressed.connect(_confirm_create_character)
	cvbox.add_child(confirm_create)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 6)
	cvbox.add_child(bottom_row)

	var reset_app_btn: Button = _make_button("ResetAppearanceButton", "Reset")
	reset_app_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_app_btn.pressed.connect(_reset_create_appearance)
	bottom_row.add_child(reset_app_btn)

	var cancel_create: Button = _make_button("CancelCreateButton", "Cancel")
	cancel_create.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_create.pressed.connect(_close_create_mode)
	bottom_row.add_child(cancel_create)


func _build_delete_confirm_modal() -> void:
	_confirm_delete_panel = PanelContainer.new()
	_confirm_delete_panel.name = "DeleteConfirmModal"
	_confirm_delete_panel.anchor_left = 0.5
	_confirm_delete_panel.anchor_right = 0.5
	_confirm_delete_panel.anchor_top = 0.5
	_confirm_delete_panel.anchor_bottom = 0.5
	_confirm_delete_panel.offset_left = -155.0
	_confirm_delete_panel.offset_right = 155.0
	_confirm_delete_panel.offset_top = -72.0
	_confirm_delete_panel.offset_bottom = 72.0
	_confirm_delete_panel.visible = false
	_confirm_delete_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#e07a7a"), 12, 2))
	_ui_layer.add_child(_confirm_delete_panel)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 10)
	_confirm_delete_panel.add_child(dvbox)

	_confirm_delete_label = Label.new()
	_confirm_delete_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_delete_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_delete_label.add_theme_font_size_override("font_size", 12)
	dvbox.add_child(_confirm_delete_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	dvbox.add_child(btn_row)

	var yes_btn: Button = _make_button("ConfirmDeleteYesBtn", "Delete", false, true)
	yes_btn.custom_minimum_size = Vector2(110.0, 32.0)
	yes_btn.pressed.connect(_confirm_delete_character)
	btn_row.add_child(yes_btn)

	var no_btn: Button = _make_button("ConfirmDeleteNoBtn", "Cancel")
	no_btn.custom_minimum_size = Vector2(110.0, 32.0)
	no_btn.pressed.connect(func() -> void: _confirm_delete_panel.visible = false)
	btn_row.add_child(no_btn)


func _get_store() -> CharacterProfileStore:
	return get_node_or_null("/root/CharacterStore") as CharacterProfileStore


func _refresh_slot_list() -> void:
	for child in _slot_list_box.get_children():
		child.queue_free()
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var active_id: String = store.active_character_id
	var emblem_tex: Texture2D = load(HUD_EMBLEM_PATH) as Texture2D
	for p in store.profiles:
		var cid: String = str(p.get("id", ""))
		var is_sel: bool = cid == active_id
		var card_btn := Button.new()
		card_btn.name = "SlotBtn_" + cid
		card_btn.focus_mode = Control.FOCUS_NONE
		card_btn.custom_minimum_size = Vector2(0.0, 50.0)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.13, 0.30, 0.22, 0.94) if is_sel else Color(0.09, 0.12, 0.16, 0.88)
		st.border_color = Color("#f0d484") if is_sel else Color(0.55, 0.48, 0.34, 0.85)
		st.set_border_width_all(2 if is_sel else 1)
		st.set_corner_radius_all(9)
		var hov := st.duplicate() as StyleBoxFlat
		hov.bg_color = st.bg_color.lightened(0.12)
		card_btn.add_theme_stylebox_override("normal", st)
		card_btn.add_theme_stylebox_override("hover", hov)
		card_btn.add_theme_stylebox_override("pressed", hov)

		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8.0
		row.offset_right = -8.0
		row.offset_top = 5.0
		row.offset_bottom = -5.0
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 8)
		card_btn.add_child(row)

		var portrait_box := PanelContainer.new()
		portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pb_style := StyleBoxFlat.new()
		pb_style.bg_color = Color(0.05, 0.08, 0.10, 0.95)
		pb_style.border_color = Color("#8ff0b8") if is_sel else GOLD_BORDER
		pb_style.set_border_width_all(1)
		pb_style.set_corner_radius_all(18)
		portrait_box.add_theme_stylebox_override("panel", pb_style)
		portrait_box.custom_minimum_size = Vector2(36.0, 36.0)
		if emblem_tex != null:
			var ptex := TextureRect.new()
			ptex.texture = emblem_tex
			ptex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ptex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ptex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			portrait_box.add_child(ptex)
		row.add_child(portrait_box)

		var info_col := VBoxContainer.new()
		info_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_col.add_theme_constant_override("separation", 1)
		info_col.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(info_col)

		var name_l := Label.new()
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_l.text = str(p.get("name", "Hero"))
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.add_theme_color_override("font_color", Color("#fff4d2") if is_sel else Color(0.92, 0.91, 0.86))
		info_col.add_child(name_l)

		var meta_l := Label.new()
		meta_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meta_l.text = "Lv.%d %s · %s" % [
			int(p.get("level", 1)),
			str(p.get("archetype", "Warden")),
			"Male" if bool(p.get("is_male", true)) else "Female",
		]
		meta_l.add_theme_font_size_override("font_size", 10)
		meta_l.add_theme_color_override("font_color", Color("#8ff0b8") if is_sel else Color(0.72, 0.78, 0.76))
		info_col.add_child(meta_l)

		card_btn.pressed.connect(func() -> void:
			_close_create_mode()
			store.select_character(cid)
			_target_yaw = 0.0
			_refresh_slot_list()
			_load_active_preview(true)
		)
		_slot_list_box.add_child(card_btn)

	var is_empty: bool = store.profiles.is_empty()
	_create_btn.disabled = store.profiles.size() >= CharacterProfileStore.MAX_SLOTS
	_delete_btn.disabled = is_empty
	if _enter_world_btn != null:
		_enter_world_btn.disabled = not store.has_valid_active_character()
	if _empty_roster_panel != null and not _create_panel.visible:
		_empty_roster_panel.visible = is_empty
	if _detail_panel != null and not _create_panel.visible:
		_detail_panel.visible = not is_empty
	if _rot_row != null:
		_rot_row.visible = not is_empty or _create_panel.visible


func _clear_preview_model() -> void:
	if _male_presentation != null:
		_male_presentation.deactivate()
	if _female_ctrl != null:
		_female_ctrl.teardown()
	if _female_vfx != null:
		_female_vfx.detach_weapon_vfx()
		_female_vfx.set_active(false)
	if _preview_model != null:
		_preview_pivot.remove_child(_preview_model)
		_preview_model.queue_free()
		_preview_model = null


func get_male_selection_controller() -> MaleHeroSelectionController:
	return _male_ctrl


func get_female_selection_controller() -> FemaleHeroSelectionController:
	return _female_ctrl


func get_male_selection_vfx() -> MaleHeroSelectionVFX:
	return _male_vfx


func get_female_selection_vfx() -> FemaleHeroSelectionVFX:
	return _female_vfx


func get_male_selection_presentation() -> MaleHeroSelectionPresentation:
	return _male_presentation


func _load_active_preview(play_effects: bool = false) -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or not store.has_valid_active_character():
		_clear_preview_model()
		return
	var p: Dictionary = store.get_active_profile()
	if p.is_empty():
		_clear_preview_model()
		return
	var is_male: bool = bool(p.get("is_male", true))
	var tint_name: String = str(p.get("outfit_tint", "Classic"))
	_preview_hero_model(is_male, tint_name, play_effects)

	var stats: Dictionary = store.get_total_stats(p)
	var hp_val: int = int(stats.get("hp", 100))
	var mp_val: int = int(stats.get("mp", 100))
	_detail_name.text = str(p.get("name", "Kaelen"))
	_detail_meta.text = "Lv.%d %s · %s Style\n%s" % [
		int(p.get("level", 1)),
		str(p.get("archetype", "Warden")),
		tint_name,
		store.get_saved_progress_summary(p),
	]
	_detail_hp_lbl.text = "HP: %d  (Gear +%d)" % [hp_val, int(stats.get("bonus_hp", 0))]
	_detail_hp_bar.value = float(hp_val)
	_detail_mp_lbl.text = "MP: %d" % mp_val
	_detail_mp_bar.value = float(mp_val)
	_detail_stats.text = "ATK: %d (+%d)   |   DEF: %d (+%d)\nCRIT: %d%% (+%d%%)" % [
		int(stats.get("atk", 16)),
		int(stats.get("bonus_atk", 0)),
		int(stats.get("def", 8)),
		int(stats.get("bonus_def", 0)),
		int(stats.get("crit", 10)),
		int(stats.get("bonus_crit", 0)),
	]
	var eq: Dictionary = p.get("equipped", {}) as Dictionary
	var w_item: Dictionary = store.get_item_by_id(p, str(eq.get("weapon", "")))
	var a_item: Dictionary = store.get_item_by_id(p, str(eq.get("armor", "")))
	var acc_item: Dictionary = store.get_item_by_id(p, str(eq.get("accessory", "")))

	_detail_weapon_lbl.text = "• Weapon: %s" % str(w_item.get("name", "None"))
	_detail_weapon_lbl.add_theme_color_override("font_color", store.get_rarity_color(str(w_item.get("rarity", "Common"))))
	_detail_armor_lbl.text = "• Armor: %s" % str(a_item.get("name", "None"))
	_detail_armor_lbl.add_theme_color_override("font_color", store.get_rarity_color(str(a_item.get("rarity", "Common"))))
	_detail_acc_lbl.text = "• Accessory: %s" % str(acc_item.get("name", "None"))
	_detail_acc_lbl.add_theme_color_override("font_color", store.get_rarity_color(str(acc_item.get("rarity", "Common"))))


func _preview_hero_model(is_male: bool, tint_name: String, play_intro: bool = false) -> void:
	_clear_preview_model()
	_preview_is_male = is_male

	var path: String = HERO_MALE_PATH if is_male else HERO_FEMALE_PATH
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return
	_preview_model = scene.instantiate() as Node3D
	_preview_model.name = "PreviewHeroModel"
	_preview_pivot.add_child(_preview_model)
	var store: CharacterProfileStore = _get_store()
	var tint_col: Color = store.get_outfit_tint_color(tint_name) if store != null else Color.WHITE
	ToonShaderApplier.apply_to_node(_preview_model, tint_col)
	_ground_preview_model(_preview_model)
	var attach_info: Dictionary = WeaponAttachmentHelper.attach_dragon_sword(_preview_model, is_male, true)
	var sword_node: Node3D = attach_info.get("sword", null) as Node3D

	if is_male:
		# Independent Male Hero grounded presentation & exclusive MALE_HERO_SELECTION_VFX
		if _female_vfx != null:
			_female_vfx.detach_weapon_vfx()
			_female_vfx.set_active(false)
		if _male_presentation != null:
			_male_presentation.activate_male_hero(_preview_model, sword_node, play_intro)
		if play_intro:
			var is_muted: bool = store.audio_muted if store != null else false
			if _select_sfx_player != null and not is_muted and DisplayServer.get_name() != "headless":
				_select_sfx_player.play()
			if _detail_panel != null and _detail_panel.visible:
				_detail_panel.modulate = Color(1.0, 1.0, 1.0, 0.45)
				var dtw: Tween = create_tween()
				dtw.tween_property(_detail_panel, "modulate:a", 1.0, 0.25).set_ease(Tween.EASE_OUT)
	else:
		# Independent Female Hero grounded animation & exclusive FEMALE_HERO_SELECTION_VFX
		if _male_presentation != null:
			_male_presentation.deactivate()
		if _female_ctrl != null:
			_female_ctrl.setup(_preview_model, play_intro, sword_node)
		if _female_vfx != null:
			_female_vfx.set_active(true)
			_female_vfx.attach_weapon_vfx(sword_node)
			if play_intro:
				_female_vfx.trigger_selection_pulse()
		if play_intro:
			var is_muted: bool = store.audio_muted if store != null else false
			if _select_sfx_player != null and not is_muted and DisplayServer.get_name() != "headless":
				_select_sfx_player.play()
			if _detail_panel != null and _detail_panel.visible:
				_detail_panel.modulate = Color(1.0, 1.0, 1.0, 0.45)
				var dtw: Tween = create_tween()
				dtw.tween_property(_detail_panel, "modulate:a", 1.0, 0.25).set_ease(Tween.EASE_OUT)


func _ground_preview_model(model: Node3D) -> void:
	var min_y: float = _compute_min_mesh_y(model, Transform3D.IDENTITY)
	if is_finite(min_y):
		model.position = Vector3(0.0, -min_y, 0.0)
	else:
		model.position = Vector3.ZERO


func _compute_min_mesh_y(node: Node, parent_xform: Transform3D) -> float:
	var cur: Transform3D = parent_xform
	if node is Node3D:
		cur = parent_xform * (node as Node3D).transform
	var best: float = 1e+64
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			for ix in [0.0, 1.0]:
				for iy in [0.0, 1.0]:
					for iz in [0.0, 1.0]:
						var corner: Vector3 = aabb.position + Vector3(aabb.size.x * ix, aabb.size.y * iy, aabb.size.z * iz)
						best = minf(best, (cur * corner).y)
	for c in node.get_children():
		best = minf(best, _compute_min_mesh_y(c, cur))
	return best


func _open_create_mode() -> void:
	_detail_panel.visible = false
	if _empty_roster_panel != null:
		_empty_roster_panel.visible = false
	_create_panel.visible = true
	if _rot_row != null:
		_rot_row.visible = true
	_reset_create_appearance()


func _reset_create_appearance() -> void:
	_create_name_input.text = ""
	_create_is_male = true
	_create_tint_name = "Classic"
	_tint_label.text = "Outfit Style: Classic"
	_target_yaw = 0.0
	_target_cam_dist = 3.85
	_refresh_create_highlights()
	_preview_hero_model(_create_is_male, _create_tint_name, false)


func _refresh_create_highlights() -> void:
	if _male_btn != null:
		_male_btn.modulate = Color(1.22, 1.26, 0.94) if _create_is_male else Color(0.84, 0.86, 0.88)
	if _female_btn != null:
		_female_btn.modulate = Color(1.22, 1.26, 0.94) if not _create_is_male else Color(0.84, 0.86, 0.88)
	for tname in _tint_buttons.keys():
		var b: Button = _tint_buttons[tname] as Button
		if b != null:
			b.modulate = Color(1.24, 1.28, 0.94) if String(tname) == _create_tint_name else Color(0.84, 0.86, 0.88)


func _close_create_mode() -> void:
	_create_panel.visible = false
	var store: CharacterProfileStore = _get_store()
	var is_empty: bool = store == null or store.profiles.is_empty()
	_detail_panel.visible = not is_empty
	if _empty_roster_panel != null:
		_empty_roster_panel.visible = is_empty
	if _rot_row != null:
		_rot_row.visible = not is_empty
	if is_empty:
		_clear_preview_model()


func _cycle_create_tint() -> void:
	var keys: Array = CharacterProfileStore.OUTFIT_TINTS.keys()
	var idx: int = keys.find(_create_tint_name)
	idx = (idx + 1) % keys.size()
	_create_tint_name = str(keys[idx])
	_tint_label.text = "Outfit Style: %s" % _create_tint_name
	_preview_hero_model(_create_is_male, _create_tint_name)


func _confirm_create_character() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null:
		return
	var created: Dictionary = store.create_character(_create_name_input.text, _create_is_male, _create_tint_name)
	if not created.is_empty():
		_close_create_mode()
		_refresh_slot_list()
		_load_active_preview(true)


func _request_delete_selected() -> void:
	var store: CharacterProfileStore = _get_store()
	if store == null or store.profiles.is_empty():
		return
	var p: Dictionary = store.get_active_profile()
	if p.is_empty():
		return
	_pending_delete_id = str(p.get("id", ""))
	_confirm_delete_label.text = "Delete hero \"%s\"?\nThis action cannot be undone." % str(p.get("name", ""))
	_confirm_delete_panel.visible = true


func _confirm_delete_character() -> void:
	_confirm_delete_panel.visible = false
	var store: CharacterProfileStore = _get_store()
	if store != null and not _pending_delete_id.is_empty():
		store.delete_character(_pending_delete_id)
		_pending_delete_id = ""
		_refresh_slot_list()
		_load_active_preview(false)
