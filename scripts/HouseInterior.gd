extends Node3D

const INTERIOR_ORIGIN := Vector3(0.0, 120.0, -600.0)

var bed_pos: Vector3
var sofa_pos: Vector3
var tv_pos: Vector3
var kitchen_pos: Vector3
var exit_pos: Vector3

func _ready() -> void:
	position = INTERIOR_ORIGIN
	_build_shell()
	_populate_furniture()

func _build_shell() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.68, 0.48, 0.32)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.96, 0.91, 0.85)
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.98, 0.96, 0.92)

	# 16m x 14m x 5m ENCLOSED ROOM (Floor + 4 Walls + Ceiling!)
	_make_box(Vector3(16.4, 0.4, 14.4), Vector3(0, -0.2, 0), floor_mat)
	_make_box(Vector3(16.4, 0.4, 14.4), Vector3(0, 5.2, 0), ceil_mat)
	_make_box(Vector3(16.4, 5.2, 0.4), Vector3(0, 2.5, -7.0), wall_mat)
	_make_box(Vector3(16.4, 5.2, 0.4), Vector3(0, 2.5, 7.0), wall_mat)
	_make_box(Vector3(0.4, 5.2, 14.4), Vector3(-8.0, 2.5, 0), wall_mat)
	_make_box(Vector3(0.4, 5.2, 14.4), Vector3(8.0, 2.5, 0), wall_mat)

	# Cozy Warm Chandelier Lights
	for lx in [-3.5, 3.5]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.90, 0.72)
		light.light_energy = 1.9
		light.omni_range = 16.0
		light.position = Vector3(lx, 4.4, 0)
		add_child(light)

func _make_box(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(mi)
	sb.add_child(cs)
	add_child(sb)

func _place_item(path: String, pos: Vector3, target_h: float, yaw: float = 0.0, add_col: bool = true) -> Node3D:
	var packed := load(path) as PackedScene
	if not packed: return null
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	var inst := packed.instantiate() as Node3D
	holder.add_child(inst)
	WorldUtil.fit_model_height(inst, target_h, true)
	if add_col:
		WorldUtil.add_box_collider(holder, inst)
	add_child(holder)
	return holder

func _populate_furniture() -> void:
	_place_item("res://assets/models/interior/Carpet_1.glb", Vector3(0.0, 0.02, 0.0), 0.06, 0.0, false)
	_place_item("res://assets/models/interior/Bed_King.glb", Vector3(-5.0, 0.0, -4.4), 1.35, 0.0, true)
	_place_item("res://assets/models/interior/Couch_L.glb", Vector3(1.5, 0.0, -2.5), 1.15, 0.0, true)
	_place_item("res://assets/models/interior/Table_RoundLarge.glb", Vector3(1.5, 0.0, 0.2), 0.72, 0.0, true)
	_place_item("res://assets/models/interior/tv.glb", Vector3(1.5, 0.0, 4.6), 1.45, PI, true)
	_place_item("res://assets/models/interior/Kitchen_Fridge.glb", Vector3(6.6, 0.0, -5.6), 2.3, -PI * 0.5, true)
	_place_item("res://assets/models/interior/Kitchen_Oven_Large.glb", Vector3(6.6, 0.0, -3.5), 1.3, -PI * 0.5, true)
	_place_item("res://assets/models/interior/Kitchen_Sink.glb", Vector3(6.6, 0.0, -1.6), 1.25, -PI * 0.5, true)
	_place_item("res://assets/models/interior/Bookshelf.glb", Vector3(-7.0, 0.0, 1.5), 2.2, PI * 0.5, true)
	_place_item("res://assets/models/interior/Light_Desk.glb", Vector3(-6.8, 0.0, -5.8), 1.2, 0.0, true)
	_place_item("res://assets/models/interior/plant.glb", Vector3(6.6, 0.0, 5.5), 1.35, 0.0, true)
	_place_item("res://assets/models/interior/Door_Double.glb", Vector3(-4.5, 0.0, 6.65), 2.6, PI, false)

	bed_pos = INTERIOR_ORIGIN + Vector3(-5.0, 0.85, -4.4)
	sofa_pos = INTERIOR_ORIGIN + Vector3(1.5, 0.55, -2.5)
	tv_pos = INTERIOR_ORIGIN + Vector3(1.5, 0.0, 4.6)
	kitchen_pos = INTERIOR_ORIGIN + Vector3(6.0, 0.0, -3.5)
	exit_pos = INTERIOR_ORIGIN + Vector3(-4.5, 0.0, 6.3)

func get_spawn_pos() -> Vector3:
	return INTERIOR_ORIGIN + Vector3(-3.5, 0.1, 4.4)
