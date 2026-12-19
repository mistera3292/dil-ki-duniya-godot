extends CharacterBody3D

@export var is_boss: bool = false
var max_hp: int = 80
var hp: int = 80
var home_pos: Vector3 = Vector3.ZERO
var respawn_timer: float = 0.0

var visual: Node3D
var anim: AnimationPlayer
var col: CollisionShape3D
var attack_cd: float = 0.0

func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	home_pos = global_position
	max_hp = 220 if is_boss else 75
	hp = max_hp

	col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.85 if is_boss else 0.45
	cap.height = 2.8 if is_boss else 1.85
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	add_child(col)

	var path := "res://assets/models/chars/orc_boss.glb" if is_boss else "res://assets/models/chars/knight_npc.glb"
	var packed := load(path) as PackedScene
	if packed:
		visual = Node3D.new()
		var inst := packed.instantiate() as Node3D
		visual.add_child(inst)
		add_child(visual)
		WorldUtil.fit_model_height(inst, 3.0 if is_boss else 1.85, true)
		anim = _find_anim(inst)
		if anim:
			for an in anim.get_animation_list():
				if "Idle" in an or "Walk" in an or "Run" in an:
					var a := anim.get_animation(an)
					if a:
						a.loop_mode = Animation.LOOP_LINEAR
			_play("Idle")

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_anim(c)
		if r: return r
	return null

func _play(hint: String) -> void:
	if not anim: return
	for an in anim.get_animation_list():
		if hint in an:
			if anim.current_animation != an:
				anim.play(an, 0.15)
			return

func take_hit(dmg: int, knock_dir: Vector3) -> void:
	if respawn_timer > 0.0:
		return
	hp -= dmg
	velocity += knock_dir * 6.5
	GameState.toast("⚔️ Hit! %d HP left" % max(hp, 0))
	if hp <= 0:
		respawn_timer = 28.0
		visible = false
		col.disabled = true
		var reward := 180 if is_boss else 45
		GameState.add_coins(reward)
		GameState.gain_xp(140 if is_boss else 40)
		GameState.stats["enemies"] = int(GameState.stats.get("enemies", 0)) + 1
		GameState.save_game()
		GameState.toast("🏆 Defeated! +%d 🪙" % reward)

func _physics_process(delta: float) -> void:
	if respawn_timer > 0.0:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			hp = max_hp
			global_position = home_pos
			visible = true
			col.disabled = false
		return

	if attack_cd > 0.0: attack_cd -= delta
	if not is_on_floor():
		velocity.y -= 20.0 * delta

	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and not GameState.in_interior:
		var p := players[0] as Node3D
		var dist := global_position.distance_to(p.global_position)
		if dist < (26.0 if is_boss else 16.0) and dist > 2.1:
			var d := (p.global_position - global_position)
			d.y = 0
			d = d.normalized()
			var spd := 4.4 if is_boss else 3.8
			velocity.x = d.x * spd
			velocity.z = d.z * spd
			if visual:
				visual.rotation.y = lerp_angle(visual.rotation.y, atan2(d.x, d.z), delta * 7.0)
			_play("Walk")
		elif dist <= 2.1:
			velocity.x = 0
			velocity.z = 0
			if attack_cd <= 0.0:
				attack_cd = 1.6
				_play("Attack")
				GameState.hp = maxf(5.0, GameState.hp - (10.0 if is_boss else 5.0))
		else:
			velocity.x = lerpf(velocity.x, 0.0, delta * 5.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 5.0)
			_play("Idle")
	move_and_slide()
