extends Node3D

const CHUNK_SIZE := 256.0
const LOAD_RADIUS := 1 # 3x3 = 768m x 768m active high-detail window across 2048m+ world

var loaded_chunks: Dictionary = {} # Vector2i -> Node3D
var prop_scenes: Dictionary = {}
var interactables: Array[Dictionary] = [] # global static POIs (Villa Door, Showroom, Waypoints)
var active_harvestables: Array[Node3D] = []

var terrain_mat: StandardMaterial3D
var ocean_mesh: MeshInstance3D

func _ready() -> void:
	terrain_mat = StandardMaterial3D.new()
	terrain_mat.vertex_color_use_as_albedo = true
	terrain_mat.roughness = 0.88

	# Vast Ocean Plane under entire 2km x 2km+ world
	ocean_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600, 3600)
	var om := StandardMaterial3D.new()
	om.albedo_color = Color(0.08, 0.56, 0.78, 0.86)
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.roughness = 0.12
	om.metallic = 0.25
	pm.material = om
	ocean_mesh.mesh = pm
	ocean_mesh.position = Vector3(0, WorldUtil.WATER_LEVEL, 0)
	add_child(ocean_mesh)

	_preload_scenes()
	_build_global_waypoints()
	update_chunks(Vector3(-60, 2, 20))

func _preload_scenes() -> void:
	var table := {
		"b1": "res://assets/models/city/Building1_Large.glb",
		"b2": "res://assets/models/city/Building2_Large.glb",
		"b3": "res://assets/models/city/Building3_Big.glb",
		"b4": "res://assets/models/city/Building4.glb",
		"h1": "res://assets/models/city/House1.glb",
		"h2": "res://assets/models/city/House2.glb",
		"b3s": "res://assets/models/city/3Story_Balcony.glb",
		"b2s": "res://assets/models/city/2Story_Sign.glb",
		"b2c": "res://assets/models/city/2Story_Columns.glb",
		"villa": "res://assets/models/city/house_villa.glb",
		"street": "res://assets/models/city/Street_Straight.glb",
		"street4": "res://assets/models/city/Street_4Way.glb",
		"lamp": "res://assets/models/city/Streetlight_Double.glb",
		"tlight": "res://assets/models/city/TrafficLight.glb",
		"palm": "res://assets/models/nature/PalmTree_1.glb",
		"pine": "res://assets/models/nature/PineTree_1.glb",
		"birch": "res://assets/models/nature/BirchTree_1.glb",
		"sakura": "res://assets/models/nature/BirchTree_Autumn_1.glb",
		"rock": "res://assets/models/nature/Rock_1.glb",
		"berry": "res://assets/models/nature/BushBerries_1.glb",
		"flower": "res://assets/models/nature/Flowers.glb",
		"fountain": "res://assets/models/nature/fountain.glb",
		"campfire": "res://assets/models/nature/campfire.glb",
		"boat": "res://assets/models/vehicles/boat.glb",
		"car_sports": "res://assets/models/vehicles/car_sports.glb",
		"car_suv": "res://assets/models/vehicles/car_suv.glb",
		"horse": "res://assets/models/vehicles/horse.glb",
		"npc_mage": "res://assets/models/chars/mage_npc.glb",
		"npc_knight": "res://assets/models/chars/knight_npc.glb"
	}
	for k in table:
		prop_scenes[k] = load(table[k]) as PackedScene

func _build_global_waypoints() -> void:
	for wp in GameState.WAYPOINTS:
		var p: Vector3 = wp["pos"]
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.5
		cyl.bottom_radius = 0.9
		cyl.height = 4.2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.78, 0.98)
		mat.emission_enabled = true
		mat.emission = Color(0.22, 0.78, 0.98)
		mat.emission_energy_multiplier = 1.6
		cyl.material = mat
		pillar.mesh = cyl
		pillar.position = Vector3(p.x, WorldUtil.terrain_height(p.x, p.z) + 2.1, p.z)
		add_child(pillar)
		interactables.append({"id": "wp:" + wp["id"], "wp": wp, "pos": pillar.position})

func update_chunks(player_pos: Vector3) -> void:
	if GameState.in_interior:
		return
	var pcx := int(floor(player_pos.x / CHUNK_SIZE))
	var pcz := int(floor(player_pos.z / CHUNK_SIZE))

	var needed: Array[Vector2i] = []
	for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for dz in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			needed.append(Vector2i(pcx + dx, pcz + dz))

	# Unload distant chunks
	for key in loaded_chunks.keys():
		if abs(key.x - pcx) > LOAD_RADIUS + 1 or abs(key.y - pcz) > LOAD_RADIUS + 1:
			(loaded_chunks[key] as Node).queue_free()
			loaded_chunks.erase(key)

	# Load missing chunks cleanly
	for c in needed:
		if not loaded_chunks.has(c):
			var chunk := _generate_chunk(c.x, c.y)
			loaded_chunks[c] = chunk
			add_child(chunk)

func _generate_chunk(cx: int, cz: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [cx, cz]
	var ox := cx * CHUNK_SIZE
	var oz := cz * CHUNK_SIZE
	root.position = Vector3(ox, 0, oz)

	# 1. Build Heightmapped Vertex-Colored Terrain Mesh + Collision
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 24
	var cell := CHUNK_SIZE / float(steps)

	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	for gz in steps + 1:
		for gx in steps + 1:
			var lx := gx * cell
			var lz := gz * cell
			var wx := ox + lx
			var wz := oz + lz
			var y := WorldUtil.terrain_height(wx, wz)
			verts.append(Vector3(lx, y, lz))
			cols.append(_biome_color(wx, wz, y))

	for gz in steps:
		for gx in steps:
			var i0 := gz * (steps + 1) + gx
			var i1 := i0 + 1
			var i2 := i0 + (steps + 1)
			var i3 := i2 + 1
			for idx in [i0, i1, i2, i1, i3, i2]:
				st.set_color(cols[idx])
				st.add_vertex(verts[idx])

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = terrain_mat
	mi.create_trimesh_collision()
	root.add_child(mi)

	# 2. Populate Rich Props per Zone
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(cx, cz))

	var is_city := (cx >= -2 and cx <= -1 and cz >= -2 and cz <= -1)
	if is_city:
		_populate_city_chunk(root, ox, oz, cx, cz, rng)
	else:
		_populate_nature_chunk(root, ox, oz, cx, cz, rng)

	return root

func _biome_color(x: float, z: float, y: float) -> Color:
	if y < 0.0:
		return Color(0.84, 0.74, 0.48)
	var b := WorldUtil.get_biome_id(x, z)
	match b:
		"city": return Color(0.28, 0.30, 0.35)
		"sanctuary": return Color(0.32, 0.74, 0.42)
		"beach": return Color(0.92, 0.80, 0.52)
		"peaks": return Color(0.38, 0.34, 0.42) if y > 8.0 else Color(0.24, 0.54, 0.34)
		"ocean": return Color(0.88, 0.76, 0.50) if y < 1.5 else Color(0.28, 0.68, 0.36)
		_: return Color(0.23, 0.60, 0.34)

func _spawn_prop(parent: Node3D, key: String, local_pos: Vector3, target_h: float, yaw: float = 0.0, add_col: bool = true, trimesh_col: bool = false) -> Node3D:
	var packed: PackedScene = prop_scenes.get(key)
	if not packed:
		return null
	var holder := Node3D.new()
	holder.position = local_pos
	holder.rotation.y = yaw
	var inst := packed.instantiate() as Node3D
	holder.add_child(inst)
	WorldUtil.fit_model_height(inst, target_h, true)
	if trimesh_col:
		WorldUtil.add_trimesh_colliders(inst)
	elif add_col:
		WorldUtil.add_box_collider(holder, inst)
	parent.add_child(holder)
	return holder

func _populate_city_chunk(root: Node3D, ox: float, oz: float, _cx: int, _cz: int, rng: RandomNumberGenerator) -> void:
	# Connected 24m Road Grid inside City (local 0..256)
	var road_coords := [96.0] # Main avenues per 256m city chunk
	for rx in range(12, 256, 96):
		for rz in range(12, 256, 24):
			var key := "street4" if (rz - 12) % 96 == 0 else "street"
			_spawn_road_tile(root, key, Vector3(rx, 2.02, rz), 24.0, 0.0)
	for rz in range(12, 256, 96):
		for rx in range(12, 256, 24):
			if (rx - 12) % 96 != 0:
				_spawn_road_tile(root, "street", Vector3(rx, 2.02, rz), 24.0, PI * 0.5)

	# Streetlights + Detailed Multi-Story Buildings flanking avenues
	var b_keys := ["b1", "b2", "b3", "b4", "b3s", "b2s", "b2c", "h1", "h2"]
	for bx in [48.0, 144.0, 224.0]:
		for bz in [48.0, 144.0, 224.0]:
			var bk: String = b_keys[rng.randi() % b_keys.size()]
			var bh := rng.randf_range(12.0, 22.0) if bk.begins_with("b") else rng.randf_range(7.0, 10.0)
			_spawn_prop(root, bk, Vector3(bx, 2.0, bz), bh, float(rng.randi() % 4) * PI * 0.5, true, false)
			_spawn_prop(root, "lamp", Vector3(bx - 16.0, 2.0, bz - 16.0), 5.5, 0.0, false)

	# Clothed NPCs along sidewalks
	for i in 3:
		var nx := rng.randf_range(28.0, 230.0)
		var nz := rng.randf_range(28.0, 230.0)
		var npc_key := "npc_mage" if i % 2 == 0 else "npc_knight"
		var npc := _spawn_prop(root, npc_key, Vector3(nx, 2.0, nz), 1.82, rng.randf() * TAU, true)
		if npc:
			_play_idle_loop(npc)

	# Showroom & Plaza in chunk (-256..0, -256..0)
	if ox == -256.0 and oz == -256.0:
		_spawn_prop(root, "car_sports", Vector3(115.0, 2.0, 110.0), 1.48, 0.4, true)
		_spawn_prop(root, "car_suv", Vector3(122.0, 2.0, 110.0), 1.55, -0.3, true)
		_spawn_prop(root, "sakura", Vector3(84.0, 2.0, 84.0), 7.5, 0.0, true)

func _spawn_road_tile(parent: Node3D, key: String, pos: Vector3, tile_size: float, yaw: float) -> void:
	var packed: PackedScene = prop_scenes.get(key)
	if not packed: return
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	var inst := packed.instantiate() as Node3D
	holder.add_child(inst)
	WorldUtil.fit_road_tile(inst, tile_size)
	WorldUtil.add_trimesh_colliders(inst)
	parent.add_child(holder)

func _populate_nature_chunk(root: Node3D, ox: float, oz: float, _cx: int, _cz: int, rng: RandomNumberGenerator) -> void:
	# Couple Villa & Sanctuary in chunk (0..256, -256..0) -> local (180, y, 116)
	if ox == 0.0 and oz == -256.0:
		var vy := WorldUtil.terrain_height(180.0, -140.0)
		_spawn_prop(root, "villa", Vector3(180.0, vy, 116.0), 9.0, 0.0, true)
		_spawn_prop(root, "fountain", Vector3(164.0, WorldUtil.terrain_height(164.0, -134.0), 122.0), 2.2, 0.0, true)
		_spawn_prop(root, "campfire", Vector3(192.0, WorldUtil.terrain_height(192.0, -132.0), 124.0), 0.9, 0.0, true)
		var h_node := _spawn_prop(root, "horse", Vector3(168.0, WorldUtil.terrain_height(168.0, -155.0), 101.0), 1.9, 0.6, true)
		if h_node:
			_play_idle_loop(h_node)

	# Shore Boat in Beach chunk (-256..0, 256..512) -> (-100, y, 360)
	if ox == -256.0 and oz == 256.0:
		_spawn_prop(root, "boat", Vector3(156.0, 0.0, 105.0), 1.8, 0.5, true)

	# Trees, Rocks & Harvestables
	for i in 24:
		var lx := rng.randf_range(12.0, 244.0)
		var lz := rng.randf_range(12.0, 244.0)
		var wx := ox + lx
		var wz := oz + lz
		var y := WorldUtil.terrain_height(wx, wz)
		if y < 0.2: continue
		if Vector2(wx - 180.0, wz + 140.0).length() < 18.0: continue # keep Villa yard clear
		var b := WorldUtil.get_biome_id(wx, wz)
		var key := "pine"
		if b == "beach" or b == "ocean": key = "palm"
		elif b == "sanctuary": key = "sakura" if i % 2 == 0 else "birch"
		elif i % 4 == 0: key = "rock"
		elif i % 5 == 0: key = "berry"

		var h := rng.randf_range(5.5, 9.0) if key in ["pine", "palm", "birch", "sakura"] else rng.randf_range(1.4, 2.5)
		var prop := _spawn_prop(root, key, Vector3(lx, y, lz), h, rng.randf() * TAU, true)
		if prop and key != "rock":
			prop.add_to_group("harvestable")
			prop.set_script(preload("res://scripts/HarvestProp.gd"))

	# Flowers / ground foliage
	for i in 12:
		var lx := rng.randf_range(12.0, 244.0)
		var lz := rng.randf_range(12.0, 244.0)
		var y := WorldUtil.terrain_height(ox + lx, oz + lz)
		if y > 0.35:
			_spawn_prop(root, "flower", Vector3(lx, y, lz), 0.7, rng.randf() * TAU, false)

	# Enemies / Orc Boss in Peaks & Forest
	if ox >= 256.0 and oz >= -256.0 and oz <= 256.0:
		var es := preload("res://scripts/EnemyAI.gd")
		for k in 2:
			var ex := ox + rng.randf_range(40.0, 210.0)
			var ez := oz + rng.randf_range(40.0, 210.0)
			var ey := WorldUtil.terrain_height(ex, ez)
			if ey > 0.5:
				var en := CharacterBody3D.new()
				en.set_script(es)
				en.set("is_boss", ox == 512.0 and oz == -256.0 and k == 0)
				en.position = Vector3(ex - ox, ey + 0.3, ez - oz)
				root.add_child(en)

func _play_idle_loop(node: Node) -> void:
	var stack: Array[Node] = [node]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			var ap := n as AnimationPlayer
			for an in ap.get_animation_list():
				if "Idle" in an:
					var a := ap.get_animation(an)
					if a: a.loop_mode = Animation.LOOP_LINEAR
					ap.play(an)
					return
		for c in n.get_children():
			stack.append(c)
