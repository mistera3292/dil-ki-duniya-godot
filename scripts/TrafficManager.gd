extends Node3D

var cars: Array[Dictionary] = []

func _ready() -> void:
	var paths := [
		"res://assets/models/vehicles/car_sports.glb",
		"res://assets/models/vehicles/car_suv.glb"
	]
	# Lanes along Neo-Sakura Metro City streets (y = 2.05m flat asphalt)
	var routes := [
		{"axis": "z", "fixed": -155.0, "min": -460.0, "max": -40.0, "dir": 1.0, "start": -400.0},
		{"axis": "z", "fixed": -165.0, "min": -460.0, "max": -40.0, "dir": -1.0, "start": -120.0},
		{"axis": "z", "fixed": -251.0, "min": -460.0, "max": -40.0, "dir": 1.0, "start": -320.0},
		{"axis": "z", "fixed": -261.0, "min": -460.0, "max": -40.0, "dir": -1.0, "start": -200.0},
		{"axis": "x", "fixed": -155.0, "min": -460.0, "max": -40.0, "dir": 1.0, "start": -360.0},
		{"axis": "x", "fixed": -165.0, "min": -460.0, "max": -40.0, "dir": -1.0, "start": -140.0},
		{"axis": "x", "fixed": -251.0, "min": -460.0, "max": -40.0, "dir": 1.0, "start": -280.0},
		{"axis": "x", "fixed": -261.0, "min": -460.0, "max": -40.0, "dir": -1.0, "start": -90.0}
	]

	for i in routes.size():
		var r: Dictionary = routes[i]
		var packed := load(paths[i % paths.size()]) as PackedScene
		if not packed:
			continue
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var inst := packed.instantiate() as Node3D
		sb.add_child(inst)
		WorldUtil.fit_model_height(inst, 1.5, true)
		WorldUtil.add_box_collider(sb, inst)
		if r["axis"] == "z":
			sb.position = Vector3(r["fixed"], 2.02, r["start"])
			sb.rotation.y = 0.0 if r["dir"] > 0.0 else PI
		else:
			sb.position = Vector3(r["start"], 2.02, r["fixed"])
			sb.rotation.y = PI * 0.5 if r["dir"] > 0.0 else -PI * 0.5
		add_child(sb)
		cars.append({"node": sb, "route": r, "speed": 11.0 + float(i % 3) * 2.5})

func _process(delta: float) -> void:
	if GameState.in_interior:
		return
	var players := get_tree().get_nodes_in_group("player")
	var p_pos := (players[0] as Node3D).global_position if players.size() > 0 else Vector3(9999, 0, 9999)

	for c in cars:
		var node := c["node"] as Node3D
		var r: Dictionary = c["route"]
		if node.global_position.distance_to(p_pos) < 8.5:
			continue # Brake politely near player
		var spd: float = c["speed"] * r["dir"] * delta
		if r["axis"] == "z":
			node.position.z += spd
			if node.position.z > r["max"]: node.position.z = r["min"]
			elif node.position.z < r["min"]: node.position.z = r["max"]
		else:
			node.position.x += spd
			if node.position.x > r["max"]: node.position.x = r["min"]
			elif node.position.x < r["min"]: node.position.x = r["max"]
