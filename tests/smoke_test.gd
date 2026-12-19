extends SceneTree

func _init() -> void:
	print("=== DIL KI DUNIYA GODOT 4 ASSET & SCRIPT CHECK ===")
	var errors := 0

	var char_checks := [
		["res://assets/models/chars/boy_hero.glb", ["CharacterArmature|Idle_Neutral", "CharacterArmature|Run", "CharacterArmature|Roll", "CharacterArmature|Sword_Slash"]],
		["res://assets/models/chars/girl_hero.glb", ["CharacterArmature|Idle_Neutral", "CharacterArmature|Run", "CharacterArmature|Roll", "CharacterArmature|Sword_Slash"]],
		["res://assets/models/vehicles/horse.glb", ["AnimalArmature|Idle", "AnimalArmature|Gallop"]]
	]
	for item in char_checks:
		var path: String = item[0]
		var req_anims: Array = item[1]
		var ps := load(path) as PackedScene
		if ps == null:
			print("FAIL load: ", path); errors += 1; continue
		var inst := ps.instantiate() as Node3D
		var sk := _find_type(inst, "Skeleton3D")
		var ap := _find_type(inst, "AnimationPlayer") as AnimationPlayer
		if sk == null:
			print("FAIL no Skeleton3D in ", path); errors += 1
		if ap == null:
			print("FAIL no AnimationPlayer in ", path); errors += 1
		else:
			var anims := ap.get_animation_list()
			for req in req_anims:
				if not (req in anims):
					print("FAIL missing anim ", req, " in ", path); errors += 1
			print("OK ", path, " -> ", anims.size(), " anims")
		inst.free()

	var model_paths := [
		"res://assets/models/vehicles/car_sports.glb",
		"res://assets/models/vehicles/car_suv.glb",
		"res://assets/models/city/Street_4Way.glb",
		"res://assets/models/city/Building1_Large.glb",
		"res://assets/models/city/house_villa.glb",
		"res://assets/models/interior/Bed_King.glb",
		"res://assets/models/interior/Couch_L.glb",
		"res://assets/models/interior/tv.glb",
		"res://assets/models/chars/orc_boss.glb"
	]
	for mp in model_paths:
		var p := load(mp) as PackedScene
		if p == null:
			print("FAIL model load: ", mp); errors += 1
		else:
			var node := p.instantiate()
			print("OK model: ", mp)
			node.free()

	var scripts := [
		"res://scripts/WorldUtil.gd",
		"res://scripts/GameState.gd",
		"res://scripts/PlayerController.gd",
		"res://scripts/EnemyAI.gd",
		"res://scripts/TrafficManager.gd",
		"res://scripts/ChunkWorld.gd",
		"res://scripts/HouseInterior.gd",
		"res://scripts/HarvestProp.gd",
		"res://scripts/MiniGames.gd",
		"res://scripts/HudController.gd",
		"res://scripts/MainWorld.gd",
		"res://scripts/TitleScreen.gd"
	]
	for sp in scripts:
		var scr := load(sp) as Script
		if scr == null or not scr.can_instantiate():
			print("FAIL script compile: ", sp); errors += 1
		else:
			print("OK script: ", sp)

	if errors > 0:
		print("SMOKE TEST FAILED WITH ", errors, " ERRORS")
		quit(1)
	else:
		print("ALL GODOT 4 ASSET & SCRIPT CHECKS PASSED (0 ERRORS)")
		quit(0)

func _find_type(root: Node, cls_name: String) -> Node:
	if root.get_class() == cls_name:
		return root
	for c in root.get_children():
		var r := _find_type(c, cls_name)
		if r: return r
	return null
