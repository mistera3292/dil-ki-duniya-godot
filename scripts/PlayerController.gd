extends CharacterBody3D

const GRAVITY := 24.0
const JUMP_VEL := 9.2
const WALK_SPEED := 7.0
const RUN_SPEED := 12.0
const DASH_SPEED := 23.0

var visual_pivot: Node3D
var char_model: Node3D
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var mount_node: Node3D
var mount_anim: AnimationPlayer
var glider_mesh: MeshInstance3D
var sword_mesh: MeshInstance3D
var pet_node: Node3D
var pet_anim: AnimationPlayer

var spring_arm: SpringArm3D
var cam: Camera3D
var torch_light: OmniLight3D

var cam_yaw: float = 0.35
var cam_pitch: float = -0.35
var cam_dist: float = 7.5

var joy_vec: Vector2 = Vector2.ZERO
var dash_timer: float = 0.0
var dash_cd: float = 0.0
var attack_timer: float = 0.0
var combo_idx: int = 0
var gliding: bool = false
var torch_on: bool = false

var current_anim: String = ""
var current_gender: String = ""
var current_mount: String = ""

var joy_touch_idx: int = -1
var cam_touch_idx: int = -1
var joy_origin: Vector2 = Vector2.ZERO

signal joystick_visual(vec: Vector2, active: bool)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.78
	col.shape = cap
	col.position = Vector3(0, 0.89, 0)
	add_child(col)

	visual_pivot = Node3D.new()
	add_child(visual_pivot)

	mount_node = Node3D.new()
	mount_node.visible = false
	visual_pivot.add_child(mount_node)

	# Glider wings visible when gliding
	glider_mesh = MeshInstance3D.new()
	var wing_box := BoxMesh.new()
	wing_box.size = Vector3(2.8, 0.08, 1.0)
	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = Color(0.98, 0.45, 0.72)
	wing_mat.emission_enabled = true
	wing_mat.emission = Color(0.95, 0.55, 0.8)
	wing_mat.emission_energy_multiplier = 0.35
	wing_box.material = wing_mat
	glider_mesh.mesh = wing_box
	glider_mesh.position = Vector3(0, 2.25, -0.1)
	glider_mesh.visible = false
	visual_pivot.add_child(glider_mesh)

	torch_light = OmniLight3D.new()
	torch_light.light_color = Color(1.0, 0.78, 0.45)
	torch_light.light_energy = 0.0
	torch_light.omni_range = 18.0
	torch_light.position = Vector3(0, 2.0, 0.4)
	visual_pivot.add_child(torch_light)

	# Third-person SpringArm3D Orbit Camera (prevents clipping inside walls!)
	spring_arm = SpringArm3D.new()
	spring_arm.position = Vector3(0, 1.55, 0)
	spring_arm.spring_length = cam_dist
	spring_arm.collision_mask = 1
	add_child(spring_arm)

	cam = Camera3D.new()
	cam.far = 650.0
	cam.fov = 60.0
	spring_arm.add_child(cam)
	cam.current = true

	load_character(GameState.gender)
	spawn_pet()

func load_character(gender: String) -> void:
	if current_gender == gender and char_model != null:
		return
	current_gender = gender
	if char_model:
		char_model.queue_free()
		char_model = null

	var path := "res://assets/models/chars/girl_hero.glb" if gender == "girl" else "res://assets/models/chars/boy_hero.glb"
	var packed := load(path) as PackedScene
	if packed:
		char_model = packed.instantiate() as Node3D
		visual_pivot.add_child(char_model)
		WorldUtil.fit_model_height(char_model, 1.82, true)
		anim_player = _find_anim_player(char_model)
		skeleton = _find_skeleton(char_model)
		_setup_loops()
		play_anim("CharacterArmature|Idle_Neutral")

func spawn_pet() -> void:
	if pet_node:
		return
	var packed := load("res://assets/models/chars/shiba_pet.glb") as PackedScene
	if packed:
		pet_node = Node3D.new()
		var inst := packed.instantiate() as Node3D
		pet_node.add_child(inst)
		WorldUtil.fit_model_height(inst, 0.65, true)
		pet_anim = _find_anim_player(inst)
		if pet_anim:
			for an in pet_anim.get_animation_list():
				var a := pet_anim.get_animation(an)
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
		get_parent().call_deferred("add_child", pet_node)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var res := _find_anim_player(c)
		if res:
			return res
	return null

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var res := _find_skeleton(c)
		if res:
			return res
	return null

func _setup_loops() -> void:
	if not anim_player:
		return
	for an in anim_player.get_animation_list():
		if "Idle" in an or "Walk" in an or "Run" in an:
			var a := anim_player.get_animation(an)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR

func play_anim(anim_name: String, blend: float = 0.16) -> void:
	if not anim_player or current_anim == anim_name:
		return
	if anim_player.has_animation(anim_name):
		current_anim = anim_name
		anim_player.play(anim_name, blend)
	elif anim_player.has_animation("CharacterArmature|Idle"):
		current_anim = "CharacterArmature|Idle"
		anim_player.play("CharacterArmature|Idle", blend)

func set_mount(kind: String) -> void:
	if GameState.in_interior and kind != "":
		GameState.toast("Exit house before riding Horse or Car!")
		return
	current_mount = kind
	GameState.mounted_kind = kind
	for c in mount_node.get_children():
		c.queue_free()
	mount_anim = null
	if kind == "":
		mount_node.visible = false
		char_model.visible = true
		visual_pivot.position = Vector3.ZERO
		cam_dist = 7.5
		GameState.pose_mode = "normal"
		_clear_pose_overrides()
		return

	var path := "res://assets/models/vehicles/%s.glb" % kind
	var packed := load(path) as PackedScene
	if not packed:
		return
	var inst := packed.instantiate() as Node3D
	mount_node.add_child(inst)
	if kind == "horse":
		WorldUtil.fit_model_height(inst, 1.9, true)
		mount_anim = _find_anim_player(inst)
		if mount_anim:
			for an in mount_anim.get_animation_list():
				if "Idle" in an or "Walk" in an or "Gallop" in an:
					var a := mount_anim.get_animation(an)
					if a and not "Jump" in an:
						a.loop_mode = Animation.LOOP_LINEAR
		mount_node.visible = true
		char_model.visible = true
		GameState.pose_mode = "ride"
		cam_dist = 9.2
	else:
		WorldUtil.fit_model_height(inst, 1.48, true)
		mount_node.visible = true
		# Hide character mesh cleanly inside roofed car OR keep driver head visible cleanly
		char_model.visible = false
		GameState.pose_mode = "drive"
		GameState.stats["drove_car"] = int(GameState.stats.get("drove_car", 0)) + 1
		cam_dist = 10.5
		GameState.save_game()

func enter_pose(mode: String, world_pos: Vector3, facing_yaw: float) -> void:
	if current_mount != "":
		set_mount("")
	global_position = world_pos
	velocity = Vector3.ZERO
	visual_pivot.rotation = Vector3(0, facing_yaw, 0)
	GameState.pose_mode = mode
	if mode == "lie":
		play_anim("CharacterArmature|Idle_Neutral", 0.05)
		if anim_player:
			anim_player.pause()
		char_model.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		char_model.position = Vector3(0.0, 0.18, -0.75)
	elif mode == "sit":
		play_anim("CharacterArmature|Idle_Neutral", 0.05)
		if anim_player:
			anim_player.pause()
		char_model.rotation_degrees = Vector3.ZERO
		WorldUtil.fit_model_height(char_model, 1.82, true)
		char_model.position.y -= 0.42
		_apply_sit_bones()

func stand_up() -> void:
	if GameState.pose_mode in ["sit", "lie"]:
		GameState.pose_mode = "normal"
		_clear_pose_overrides()
		if char_model:
			char_model.rotation_degrees = Vector3.ZERO
			WorldUtil.fit_model_height(char_model, 1.82, true)
		if anim_player:
			anim_player.play("CharacterArmature|Idle_Neutral")
		current_anim = "CharacterArmature|Idle_Neutral"

func _clear_pose_overrides() -> void:
	if skeleton:
		skeleton.clear_bones_global_pose_override()

func _apply_sit_bones() -> void:
	if not skeleton:
		return
	skeleton.clear_bones_global_pose_override()
	# Bend legs cleanly forward in skeleton-space
	for bname in ["UpperLeg.L", "UpperLeg.R"]:
		var idx := skeleton.find_bone(bname)
		if idx != -1:
			var gp := skeleton.get_bone_global_pose(idx)
			gp.basis = Basis(Vector3.RIGHT, deg_to_rad(-82.0)) * gp.basis
			skeleton.set_bone_global_pose_override(idx, gp, 1.0, true)
	for bname in ["LowerLeg.L", "LowerLeg.R"]:
		var idx := skeleton.find_bone(bname)
		if idx != -1:
			var gp := skeleton.get_bone_global_pose(idx)
			gp.basis = Basis(Vector3.RIGHT, deg_to_rad(8.0)) * gp.basis
			skeleton.set_bone_global_pose_override(idx, gp, 1.0, true)

func trigger_jump() -> void:
	if GameState.pose_mode in ["sit", "lie"]:
		stand_up()
		return
	if is_on_floor():
		velocity.y = JUMP_VEL
		gliding = false
	elif not GameState.in_interior and current_mount == "" and velocity.y < 1.5:
		gliding = not gliding

func trigger_dash() -> void:
	if GameState.pose_mode in ["sit", "lie"]:
		stand_up()
	if dash_cd > 0.0 or GameState.stamina < 12.0:
		return
	GameState.stamina -= 12.0
	dash_timer = 0.28
	dash_cd = 0.70
	gliding = false
	if current_mount == "" and anim_player and anim_player.has_animation("CharacterArmature|Roll"):
		current_anim = "CharacterArmature|Roll"
		anim_player.play("CharacterArmature|Roll", 0.08)

func trigger_attack() -> void:
	if current_mount != "" or GameState.pose_mode in ["sit", "lie"]:
		return
	attack_timer = 0.42
	var seq := ["CharacterArmature|Sword_Slash", "CharacterArmature|Kick_Left", "CharacterArmature|Punch_Right"]
	var clip: String = seq[combo_idx % seq.size()]
	combo_idx += 1
	if anim_player and anim_player.has_animation(clip):
		current_anim = clip
		anim_player.play(clip, 0.06)

	# Hit nearby enemies or harvestable trees/crystals cleanly
	var fwd := visual_pivot.global_basis.z.normalized()
	var hit_origin := global_position + fwd * 1.4 + Vector3(0, 1.0, 0)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.global_position.distance_to(hit_origin) < 2.8 and enemy.has_method("take_hit"):
			enemy.take_hit(25 + GameState.level * 5, fwd)
	for prop in get_tree().get_nodes_in_group("harvestable"):
		if prop.global_position.distance_to(hit_origin) < 2.8 and prop.has_method("hit_harvest"):
			prop.hit_harvest()

func toggle_torch() -> void:
	torch_on = not torch_on
	torch_light.light_energy = 2.6 if torch_on else 0.0
	GameState.toast("🔦 Torch ON" if torch_on else "🔦 Torch OFF")

func _physics_process(delta: float) -> void:
	# Multi-input desktop + touch joystick
	var move_in := joy_vec
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move_in.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move_in.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move_in.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move_in.x += 1.0
	if move_in.length() > 1.0:
		move_in = move_in.normalized()

	if move_in.length() > 0.16 and GameState.pose_mode in ["sit", "lie"]:
		stand_up()

	if dash_cd > 0.0: dash_cd -= delta
	if dash_timer > 0.0: dash_timer -= delta
	if attack_timer > 0.0: attack_timer -= delta

	# Camera rotation
	spring_arm.rotation = Vector3(cam_pitch, cam_yaw, 0.0)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, cam_dist, clampf(delta * 8.0, 0.0, 1.0))

	# Movement relative to camera
	var speed := RUN_SPEED if move_in.length() > 0.55 else WALK_SPEED
	if current_mount == "horse": speed = 20.0
	elif current_mount == "car_sports": speed = 30.0
	elif current_mount == "car_suv": speed = 32.0
	if gliding: speed = 15.5
	if GameState.in_interior: speed = minf(speed, 6.2)

	var dir := Vector3.ZERO
	if move_in.length() > 0.12 and not (GameState.pose_mode in ["sit", "lie"]):
		var cam_basis := Basis(Vector3.UP, cam_yaw)
		var fwd := -cam_basis.z
		var right := cam_basis.x
		dir = (right * move_in.x - fwd * move_in.y).normalized()

		var target_angle := atan2(dir.x, dir.z)
		visual_pivot.rotation.y = lerp_angle(visual_pivot.rotation.y, target_angle, clampf(delta * 11.0, 0.0, 1.0))

	if dash_timer > 0.0:
		var dfwd := visual_pivot.global_basis.z.normalized()
		velocity.x = dfwd.x * DASH_SPEED
		velocity.z = dfwd.z * DASH_SPEED
	elif dir.length() > 0.01:
		velocity.x = lerpf(velocity.x, dir.x * speed, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * speed, clampf(delta * 10.0, 0.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))

	# Gravity + Glider
	if not is_on_floor():
		if gliding and velocity.y < 0.0:
			velocity.y = maxf(velocity.y - GRAVITY * 0.18 * delta, -2.6)
		else:
			velocity.y -= GRAVITY * delta
	else:
		gliding = false

	glider_mesh.visible = gliding
	move_and_slide()

	# Safety clamp so player never falls into abyss outside streamed world
	if not GameState.in_interior:
		var gh := WorldUtil.terrain_height(global_position.x, global_position.z)
		if global_position.y < gh - 1.5 and global_position.y < -4.0:
			global_position.y = gh + 0.5
			velocity.y = 0.0

	# Animations (Never T-Pose!)
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if current_mount == "horse":
		char_model.position = Vector3(0, 1.08, -0.08)
		_apply_sit_bones()
		if mount_anim:
			var ha := "AnimalArmature|Gallop" if hspeed > 3.0 else "AnimalArmature|Idle"
			if mount_anim.current_animation != ha and mount_anim.has_animation(ha):
				mount_anim.play(ha, 0.18)
	elif current_mount == "":
		if not (GameState.pose_mode in ["sit", "lie"]) and dash_timer <= 0.0 and attack_timer <= 0.0:
			if hspeed > 7.5:
				play_anim("CharacterArmature|Run")
			elif hspeed > 0.6:
				play_anim("CharacterArmature|Walk")
			else:
				play_anim("CharacterArmature|Idle_Neutral")

	# Update Shiba Companion Pet outside
	if pet_node:
		pet_node.visible = not GameState.in_interior
		if pet_node.visible:
			var target_p := global_position - visual_pivot.global_basis.z * 2.2 + visual_pivot.global_basis.x * 0.9
			target_p.y = WorldUtil.terrain_height(target_p.x, target_p.z)
			pet_node.global_position = pet_node.global_position.lerp(target_p, clampf(delta * 4.5, 0.0, 1.0))
			var pd := target_p - pet_node.global_position
			if pd.length() > 0.25:
				pet_node.rotation.y = lerp_angle(pet_node.rotation.y, atan2(pd.x, pd.z), delta * 7.0)
			if pet_anim:
				var pa := "AnimalArmature|Gallop" if hspeed > 2.0 else "AnimalArmature|Idle"
				if pet_anim.current_animation != pa and pet_anim.has_animation(pa):
					pet_anim.play(pa, 0.15)

	# Stamina / Survival Tick
	GameState.stamina = minf(100.0, GameState.stamina + delta * 8.0)
	GameState.hunger = maxf(0.0, GameState.hunger - delta * 0.10)
	GameState.thirst = maxf(0.0, GameState.thirst - delta * 0.12)
	if GameState.settings.get("day_mode", "slow") == "slow":
		GameState.clock_hour += delta * 0.014
		if GameState.clock_hour >= 24.0:
			GameState.clock_hour = 0.0
			GameState.day_count += 1
	elif GameState.settings["day_mode"] == "day": GameState.clock_hour = 12.0
	elif GameState.settings["day_mode"] == "sunset": GameState.clock_hour = 17.8
	elif GameState.settings["day_mode"] == "night": GameState.clock_hour = 22.5

func handle_touch_input(event: InputEvent, joy_rect: Rect2, ui_blocked: bool) -> void:
	if ui_blocked:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if joy_rect.has_point(st.position) and joy_touch_idx == -1:
				joy_touch_idx = st.index
				joy_origin = joy_rect.get_center()
				_update_joy(st.position, joy_rect.size.x * 0.42)
			elif st.position.x > get_viewport().get_visible_rect().size.x * 0.25 and cam_touch_idx == -1:
				cam_touch_idx = st.index
		else:
			if st.index == joy_touch_idx:
				joy_touch_idx = -1
				joy_vec = Vector2.ZERO
				emit_signal("joystick_visual", Vector2.ZERO, false)
			if st.index == cam_touch_idx:
				cam_touch_idx = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == joy_touch_idx:
			_update_joy(sd.position, joy_rect.size.x * 0.42)
		elif sd.index == cam_touch_idx:
			var sens: float = float(GameState.settings.get("cam_sens", 0.0055))
			cam_yaw -= sd.relative.x * sens
			cam_pitch = clampf(cam_pitch - sd.relative.y * sens * 0.75, -1.15, 0.28)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var sens: float = float(GameState.settings.get("cam_sens", 0.0055))
		cam_yaw -= event.relative.x * sens
		cam_pitch = clampf(cam_pitch - event.relative.y * sens * 0.75, -1.15, 0.28)

func _update_joy(pos: Vector2, max_r: float) -> void:
	var d := pos - joy_origin
	if d.length() > max_r:
		d = d.normalized() * max_r
	joy_vec = d / maxf(max_r, 1.0)
	emit_signal("joystick_visual", joy_vec, true)
