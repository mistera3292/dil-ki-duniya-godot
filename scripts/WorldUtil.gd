extends Node

const CHUNK_SIZE := 256.0
const WORLD_RADIUS := 1024.0
const WATER_LEVEL := -0.4

func get_local_bounds(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Dictionary] = [{"node": root, "xform": Transform3D.IDENTITY}]
	while stack.size() > 0:
		var item: Dictionary = stack.pop_back()
		var n: Node = item["node"]
		var xf: Transform3D = item["xform"]
		if n is Node3D and n != root:
			xf = xf * (n as Node3D).transform
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var aabb := mi.get_aabb()
			if aabb.size.length_squared() > 0.000001:
				for i in 8:
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for child in n.get_children():
			stack.append({"node": child, "xform": xf})
	return result

func fit_model_height(node: Node3D, target_height: float, center_xz: bool = true) -> AABB:
	node.position = Vector3.ZERO
	node.scale = Vector3.ONE
	var aabb := get_local_bounds(node)
	if aabb.size.y > 0.0001:
		var s := target_height / aabb.size.y
		node.scale = Vector3.ONE * s
		var min_v := aabb.position * s
		var max_v := (aabb.position + aabb.size) * s
		var cx := (min_v.x + max_v.x) * 0.5 if center_xz else 0.0
		var cz := (min_v.z + max_v.z) * 0.5 if center_xz else 0.0
		node.position = Vector3(-cx, -min_v.y, -cz)
		return AABB(Vector3(-cx, 0.0, -cz) + min_v, aabb.size * s)
	return AABB(Vector3(-0.5, 0, -0.5), Vector3(1, target_height, 1))

func fit_road_tile(node: Node3D, tile_size: float = 24.0) -> void:
	node.position = Vector3.ZERO
	node.scale = Vector3.ONE
	var aabb := get_local_bounds(node)
	var span := maxf(aabb.size.x, aabb.size.z)
	if span > 0.0001:
		var s := tile_size / span
		node.scale = Vector3.ONE * s
		var min_v := aabb.position * s
		var max_v := (aabb.position + aabb.size) * s
		var cx := (min_v.x + max_v.x) * 0.5
		var cz := (min_v.z + max_v.z) * 0.5
		node.position = Vector3(-cx, -min_v.y, -cz)

func add_trimesh_colliders(root: Node) -> void:
	var meshes: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			meshes.append(n as MeshInstance3D)
		for c in n.get_children():
			stack.append(c)
	for mi in meshes:
		if mi.mesh != null:
			mi.create_trimesh_collision()

func add_box_collider(parent: Node3D, visual: Node3D, height_scale: float = 1.0) -> void:
	var aabb := get_local_bounds(visual)
	if aabb.size.length_squared() < 0.001:
		return
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var sz := aabb.size * visual.scale
	sz.y *= height_scale
	box.size = Vector3(maxf(sz.x, 0.35), maxf(sz.y, 0.35), maxf(sz.z, 0.35))
	cs.shape = box
	var center := (aabb.position + aabb.size * 0.5) * visual.scale + visual.position
	cs.position = Vector3(center.x, sz.y * 0.5, center.z)
	sb.add_child(cs)
	parent.add_child(sb)

func smoothstep_val(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func terrain_height(x: float, z: float) -> float:
	# 1. Endless Ocean & Outer Explorable Islands beyond main island
	var edge_d := maxf(absf(x) - 620.0, absf(z) - 540.0)
	if edge_d > 0.0:
		var base_ocean := lerpf(0.0, -3.2, clampf(edge_d / 60.0, 0.0, 1.0))
		# Outer Islands grid every 360m so exploration never ends
		var gx := floorf((x + 180.0) / 360.0)
		var gz := floorf((z + 180.0) / 360.0)
		var ix := gx * 360.0
		var iz := gz * 360.0
		if absf(ix) > 660.0 or absf(iz) > 580.0:
			var dist_i := Vector2(x - ix, z - iz).length()
			if dist_i < 110.0:
				var mound := smoothstep_val(110.0, 25.0, dist_i)
				return lerpf(base_ocean, 4.5 + sin(x * 0.06) * 1.4 + cos(z * 0.06) * 1.4, mound)
		return base_ocean

	# 2. Neo-Sakura Metro City Zone (Flat, clean asphalt plateau y = 2.0m)
	var in_city_x := smoothstep_val(-540.0, -490.0, x) * (1.0 - smoothstep_val(40.0, 95.0, x))
	var in_city_z := smoothstep_val(-540.0, -490.0, z) * (1.0 - smoothstep_val(40.0, 95.0, z))
	var city_blend := in_city_x * in_city_z

	# 3. Natural rolling island terrain
	var h := 1.6 + sin(x * 0.015) * 1.2 + cos(z * 0.015) * 1.2 + sin((x + z) * 0.008) * 0.9

	# 4. Blossom Sanctuary Plateau near Couple Villa (x=180, z=-140)
	var d_villa := Vector2(x - 180.0, z + 140.0).length()
	if d_villa < 95.0:
		h = lerpf(h, 3.6, smoothstep_val(95.0, 42.0, d_villa))

	# 5. Abyssal Peaks & Ruins Mountain Ridge (x > 340, z < 160)
	if x > 320.0 and z < 200.0:
		var mt := smoothstep_val(320.0, 480.0, x) * (1.0 - smoothstep_val(80.0, 200.0, z))
		h += mt * (9.5 + sin(x * 0.03) * 3.0 + cos(z * 0.03) * 3.0)

	# 6. Southern Sandy Beach Slope (z > 150)
	if z > 150.0:
		var bt := smoothstep_val(150.0, 390.0, z)
		h = lerpf(h, 0.25, bt)
		if z > 360.0:
			h -= smoothstep_val(360.0, 480.0, z) * 2.8

	return lerpf(h, 2.0, city_blend)

func get_biome_id(x: float, z: float) -> String:
	if absf(x) > 620.0 or absf(z) > 540.0:
		return "ocean"
	if x >= -512.0 and x <= 60.0 and z >= -512.0 and z <= 60.0:
		return "city"
	if x > 60.0 and x <= 380.0 and z >= -420.0 and z <= 80.0:
		return "sanctuary"
	if z > 160.0 and x < 240.0:
		return "beach"
	if x > 340.0 and z < 180.0:
		return "peaks"
	return "forest"
