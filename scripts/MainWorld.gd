extends Node3D

var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial

var chunk_world: Node3D
var traffic: Node3D
var interior: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var arcade: Control
var bgm_player: AudioStreamPlayer

func _ready() -> void:
	_setup_sky_and_light()

	chunk_world = Node3D.new()
	chunk_world.set_script(preload("res://scripts/ChunkWorld.gd"))
	add_child(chunk_world)

	traffic = Node3D.new()
	traffic.set_script(preload("res://scripts/TrafficManager.gd"))
	add_child(traffic)

	interior = Node3D.new()
	interior.set_script(preload("res://scripts/HouseInterior.gd"))
	add_child(interior)

	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.set_script(preload("res://scripts/PlayerController.gd"))
	var spawn := Vector3(-60.0, WorldUtil.terrain_height(-60.0, 20.0) + 0.5, 20.0)
	player.position = spawn
	add_child(player)

	hud = CanvasLayer.new()
	hud.set_script(preload("res://scripts/HudController.gd"))
	hud.player_ref = player
	hud.world_ref = chunk_world
	hud.interior_ref = interior
	add_child(hud)

	var arcade_layer := CanvasLayer.new()
	arcade_layer.layer = 20
	add_child(arcade_layer)
	arcade = Control.new()
	arcade.set_script(preload("res://scripts/MiniGames.gd"))
	arcade_layer.add_child(arcade)
	hud.arcade_ref = arcade

	hud.action_triggered.connect(func(): player.trigger_attack())
	hud.jump_triggered.connect(func(): player.trigger_jump())
	hud.dash_triggered.connect(func(): player.trigger_dash())
	hud.mount_toggled.connect(_cycle_mount)
	hud.teleport_requested.connect(_teleport_to)
	player.joystick_visual.connect(func(v, _a): hud.update_joystick_visual(v))
	GameState.interior_toggled.connect(_on_toggle_interior)

	bgm_player = AudioStreamPlayer.new()
	var s := load("res://assets/audio/bgm_day.ogg") as AudioStream
	if s:
		bgm_player.stream = s
		bgm_player.volume_db = -10.0
		bgm_player.finished.connect(bgm_player.play)
		bgm_player.play()
	add_child(bgm_player)

func _setup_sky_and_light() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.45, 0.88)
	sky_mat.sky_horizon_color = Color(0.62, 0.82, 0.98)
	sky_mat.ground_bottom_color = Color(0.15, 0.25, 0.35)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_density = 0.0014
	env.fog_light_color = Color(0.65, 0.82, 0.96)
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-48, 35, 0)
	add_child(sun)

func _cycle_mount() -> void:
	if player.current_mount != "":
		player.set_mount("")
		GameState.toast("Dismounted")
	else:
		var best: String = GameState.owned_vehicles[-1] if GameState.owned_vehicles.size() > 0 else "horse"
		player.set_mount(best)
		GameState.toast("Mounted: %s" % best)

func _teleport_to(pos: Vector3) -> void:
	if GameState.in_interior:
		_on_toggle_interior(false)
	player.global_position = Vector3(pos.x, WorldUtil.terrain_height(pos.x, pos.z) + 0.6, pos.z)
	player.velocity = Vector3.ZERO
	chunk_world.update_chunks(player.global_position)
	GameState.toast("✨ Teleported!")

func _on_toggle_interior(inside: bool) -> void:
	if inside == GameState.in_interior:
		return
	if inside:
		GameState.saved_outside_pos = player.global_position
		if player.current_mount != "":
			player.set_mount("")
		GameState.in_interior = true
		GameState.stats["entered_home"] = int(GameState.stats.get("entered_home", 0)) + 1
		player.global_position = interior.get_spawn_pos()
		player.cam_dist = 4.5
		GameState.save_game()
		GameState.toast("🏡 Welcome Inside Your Villa!")
	else:
		player.stand_up()
		GameState.in_interior = false
		player.global_position = GameState.saved_outside_pos + Vector3(0, 0.3, 3.0)
		player.cam_dist = 7.5
		GameState.toast("🌴 Back Outside!")

func _input(event: InputEvent) -> void:
	var blocked: bool = (hud.active_modal != null) or arcade.visible or hud.hud_editing
	player.handle_touch_input(event, hud.joy_pad.get_global_rect(), blocked)

func _process(_delta: float) -> void:
	if not GameState.in_interior:
		chunk_world.update_chunks(player.global_position)

	# Smooth Day / Sunset / Night Lighting
	var h := GameState.clock_hour
	if h >= 7.0 and h < 16.5:
		sky_mat.sky_top_color = Color(0.16, 0.45, 0.88)
		sky_mat.sky_horizon_color = Color(0.62, 0.82, 0.98)
		world_env.environment.fog_light_color = Color(0.65, 0.82, 0.96)
		sun.light_energy = 1.15
	elif h >= 16.5 and h < 19.5:
		sky_mat.sky_top_color = Color(0.24, 0.14, 0.42)
		sky_mat.sky_horizon_color = Color(0.98, 0.48, 0.36)
		world_env.environment.fog_light_color = Color(0.62, 0.36, 0.38)
		sun.light_energy = 0.95
	else:
		sky_mat.sky_top_color = Color(0.03, 0.05, 0.14)
		sky_mat.sky_horizon_color = Color(0.10, 0.14, 0.32)
		world_env.environment.fog_light_color = Color(0.08, 0.10, 0.22)
		sun.light_energy = 0.35
