extends Node3D

var preview_holder: Node3D
var preview_char: Node3D
var name_edit: LineEdit
var play_btn: Button
var title_sub: Label

func _ready() -> void:
	_setup_stage()
	_setup_ui()
	_load_preview(GameState.gender)

func _setup_stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.12, 0.20, 0.45)
	sm.sky_horizon_color = Color(0.92, 0.52, 0.68)
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	sun.light_energy = 1.25
	add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(-1.1, 1.35, 3.6)
	cam.look_at(Vector3(-0.7, 1.0, 0.0), Vector3.UP)
	add_child(cam)

	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.3; cyl.bottom_radius = 1.4; cyl.height = 0.18
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.18, 0.22, 0.34)
	cyl.material = dmat
	disc.mesh = cyl
	disc.position = Vector3(-1.35, -0.09, 0.0)
	add_child(disc)

	preview_holder = Node3D.new()
	preview_holder.position = Vector3(-1.35, 0.0, 0.0)
	add_child(preview_holder)

func _load_preview(gender: String) -> void:
	GameState.gender = gender
	if preview_char:
		preview_char.queue_free()
	var path := "res://assets/models/chars/girl_hero.glb" if gender == "girl" else "res://assets/models/chars/boy_hero.glb"
	var packed := load(path) as PackedScene
	if packed:
		preview_char = packed.instantiate() as Node3D
		preview_holder.add_child(preview_char)
		WorldUtil.fit_model_height(preview_char, 1.85, true)
		_play_wave(preview_char)

func _play_wave(node: Node) -> void:
	var stack: Array[Node] = [node]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			var ap := n as AnimationPlayer
			for an in ap.get_animation_list():
				if "Idle" in an:
					var a := ap.get_animation(an)
					if a: a.loop_mode = Animation.LOOP_LINEAR
			if ap.has_animation("CharacterArmature|Idle_Neutral"):
				ap.play("CharacterArmature|Idle_Neutral")
			return
		for c in n.get_children():
			stack.append(c)

func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(640, 120)
	panel.size = Vector2(540, 480)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.17, 0.88)
	sb.corner_radius_top_left = 18; sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_left = 18; sb.corner_radius_bottom_right = 18
	sb.content_margin_left = 26; sb.content_margin_right = 26
	sb.content_margin_top = 24; sb.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var h1 := Label.new()
	h1.text = "✨ DIL KI DUNIYA (Godot 4 Edition)"
	h1.add_theme_font_size_override("font_size", 26)
	h1.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
	vb.add_child(h1)

	title_sub = Label.new()
	title_sub.text = "2km×2km Streamed City & Island • Clothed Animated 3D Heroes • Cars, Horse, Enterable Villa & Arcade!"
	title_sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(title_sub)

	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 12)
	var b_boy := Button.new(); b_boy.text = "🧑 Aarav (Boy)"; b_boy.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_boy.custom_minimum_size = Vector2(0, 48)
	b_boy.pressed.connect(func(): _load_preview("boy"))
	var b_girl := Button.new(); b_girl.text = "👩 Zoya (Girl)"; b_girl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_girl.custom_minimum_size = Vector2(0, 48)
	b_girl.pressed.connect(func(): _load_preview("girl"))
	g_row.add_child(b_boy); g_row.add_child(b_girl)
	vb.add_child(g_row)

	name_edit = LineEdit.new()
	name_edit.text = GameState.player_name
	name_edit.placeholder_text = "Apna naam likhein..."
	name_edit.custom_minimum_size = Vector2(0, 46)
	vb.add_child(name_edit)

	var l_row := HBoxContainer.new()
	var ur := Button.new(); ur.text = "Roman Urdu"; ur.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ur.pressed.connect(func(): GameState.settings["lang"] = "ur"; play_btn.text = GameState.t("play"))
	var en := Button.new(); en.text = "English"; en.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	en.pressed.connect(func(): GameState.settings["lang"] = "en"; play_btn.text = GameState.t("play"))
	l_row.add_child(ur); l_row.add_child(en)
	vb.add_child(l_row)

	play_btn = Button.new()
	play_btn.text = GameState.t("play")
	play_btn.custom_minimum_size = Vector2(0, 58)
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.95, 0.30, 0.55)
	pstyle.corner_radius_top_left = 14; pstyle.corner_radius_top_right = 14
	pstyle.corner_radius_bottom_left = 14; pstyle.corner_radius_bottom_right = 14
	play_btn.add_theme_stylebox_override("normal", pstyle)
	play_btn.add_theme_font_size_override("font_size", 20)
	play_btn.pressed.connect(_start_game)
	vb.add_child(play_btn)

func _start_game() -> void:
	GameState.player_name = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Humsafar"
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _process(delta: float) -> void:
	if preview_holder:
		preview_holder.rotation.y += delta * 0.65
