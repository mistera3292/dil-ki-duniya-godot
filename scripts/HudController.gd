extends CanvasLayer

signal action_triggered
signal jump_triggered
signal dash_triggered
signal mount_toggled
signal teleport_requested(pos: Vector3)

var player_ref: Node = null
var world_ref: Node = null
var interior_ref: Node = null
var arcade_ref: Control = null

var main_hud: Control
var show_hud_btn: Button
var joy_pad: Control
var joy_knob: ColorRect

var stats_box: PanelContainer
var clock_lbl: Label
var stats_lbl: Label
var btn_jump: Button
var btn_dash: Button
var btn_act: Button
var btn_mount: Button
var menu_bar: HBoxContainer
var map_btn: Button

var toast_lbl: Label
var toast_timer: float = 0.0

# HUD Customizer (Individual per-widget drag & scale!)
var hud_editing: bool = false
var editor_bar: PanelContainer
var editor_target_lbl: Label
var editor_slider: HSlider
var selected_widget: Control = null
var customizable_widgets: Dictionary = {} # key -> Control
var drag_widget: Control = null
var drag_offset: Vector2 = Vector2.ZERO

# Modals
var modal_overlay: ColorRect
var active_modal: PanelContainer = null
var modal_settings: PanelContainer
var modal_guide: PanelContainer
var modal_shop: PanelContainer
var modal_quests: PanelContainer
var modal_map: PanelContainer

var current_action_id: String = "attack"

func _ready() -> void:
	layer = 10
	main_hud = Control.new()
	main_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(main_hud)

	_build_hud_widgets()
	_build_editor_bar()
	_build_show_hud_fab()
	_build_modals()

	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_lbl.offset_top = 62
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 18)
	toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	toast_lbl.visible = false
	add_child(toast_lbl)

	GameState.toast_requested.connect(_show_toast)
	GameState.language_changed.connect(_refresh_language)
	_apply_saved_hud_layout()

func _show_toast(msg: String) -> void:
	toast_lbl.text = msg
	toast_lbl.visible = true
	toast_timer = 2.6

func _styled_panel(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_color = Color(1, 1, 1, 0.22)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _make_btn(txt: String, pos: Vector2, sz: Vector2, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.position = pos
	b.size = sz
	b.add_theme_stylebox_override("normal", _styled_panel(col))
	b.add_theme_font_size_override("font_size", 15)
	main_hud.add_child(b)
	return b

func _build_hud_widgets() -> void:
	# Stats Panel Top-Left
	stats_box = PanelContainer.new()
	stats_box.position = Vector2(18, 16)
	stats_box.size = Vector2(310, 74)
	stats_box.add_theme_stylebox_override("panel", _styled_panel(Color(0.06, 0.09, 0.16, 0.78)))
	stats_lbl = Label.new()
	stats_lbl.text = "Lv.1 • ❤️ 100 • 🪙 240"
	stats_lbl.add_theme_font_size_override("font_size", 15)
	stats_box.add_child(stats_lbl)
	main_hud.add_child(stats_box)

	# Clock & Biome Top-Center
	var clock_panel := PanelContainer.new()
	clock_panel.position = Vector2(465, 16)
	clock_panel.size = Vector2(350, 42)
	clock_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.06, 0.09, 0.16, 0.78)))
	clock_lbl = Label.new()
	clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_lbl.text = "Neo-Sakura City • Day 1"
	clock_panel.add_child(clock_lbl)
	main_hud.add_child(clock_panel)

	# Top-Right Menu Bar + Safe Eye Toggle
	menu_bar = HBoxContainer.new()
	menu_bar.position = Vector2(845, 16)
	menu_bar.size = Vector2(418, 44)
	menu_bar.add_theme_constant_override("separation", 6)
	main_hud.add_child(menu_bar)

	var items := [
		["🛍️", func(): _open_shop()],
		["📜", func(): _open_quests()],
		["📖", func(): _open_modal(modal_guide)],
		["⚙️", func(): _open_modal(modal_settings)],
		["🔦", func(): if player_ref: player_ref.toggle_torch()],
		["👁️", func(): _set_hud_hidden(true)]
	]
	for it in items:
		var mb := Button.new()
		mb.text = it[0]
		mb.custom_minimum_size = Vector2(54, 42)
		mb.add_theme_stylebox_override("normal", _styled_panel(Color(0.08, 0.12, 0.22, 0.85)))
		mb.pressed.connect(it[1])
		menu_bar.add_child(mb)

	# Map Button top-right below icons
	map_btn = _make_btn("🗺️ World Map", Vector2(1110, 68), Vector2(150, 44), Color(0.10, 0.22, 0.35, 0.86))
	map_btn.pressed.connect(_open_map)

	# Virtual Joystick Pad Bottom-Left
	joy_pad = Control.new()
	joy_pad.position = Vector2(46, 510)
	joy_pad.size = Vector2(168, 168)
	var jbg := Panel.new()
	jbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	jbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jsb := _styled_panel(Color(1, 1, 1, 0.12))
	jsb.corner_radius_top_left = 84; jsb.corner_radius_top_right = 84
	jsb.corner_radius_bottom_left = 84; jsb.corner_radius_bottom_right = 84
	jbg.add_theme_stylebox_override("panel", jsb)
	joy_pad.add_child(jbg)

	joy_knob = ColorRect.new()
	joy_knob.color = Color(1.0, 0.85, 0.45, 0.88)
	joy_knob.size = Vector2(48, 48)
	joy_knob.position = Vector2(60, 60)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_pad.add_child(joy_knob)
	main_hud.add_child(joy_pad)

	# Individual Right-Side Action Buttons (Individually Drag & Scale!)
	btn_act = _make_btn("⚔️ Attack", Vector2(1118, 558), Vector2(126, 114), Color(0.86, 0.26, 0.44, 0.90))
	btn_act.pressed.connect(func(): _do_context_action())

	btn_jump = _make_btn("⬆️ Jump\n/ Glide", Vector2(996, 588), Vector2(106, 84), Color(0.14, 0.56, 0.82, 0.88))
	btn_jump.pressed.connect(func(): emit_signal("jump_triggered"))

	btn_dash = _make_btn("💨 Dash\n/ Roll", Vector2(996, 492), Vector2(106, 80), Color(0.55, 0.26, 0.82, 0.88))
	btn_dash.pressed.connect(func(): emit_signal("dash_triggered"))

	btn_mount = _make_btn("🐎 / 🏎️\nMount", Vector2(1126, 468), Vector2(110, 74), Color(0.16, 0.64, 0.48, 0.90))
	btn_mount.pressed.connect(func(): emit_signal("mount_toggled"))

	customizable_widgets = {
		"stats": stats_box,
		"menu": menu_bar,
		"map": map_btn,
		"joy": joy_pad,
		"btn_act": btn_act,
		"btn_jump": btn_jump,
		"btn_dash": btn_dash,
		"btn_mount": btn_mount
	}

	for key in customizable_widgets:
		var w: Control = customizable_widgets[key]
		w.set_meta("hud_key", key)
		w.set_meta("orig_pos", w.position)
		w.gui_input.connect(_on_widget_gui_input.bind(w))

func _build_show_hud_fab() -> void:
	# Always clickable top-right pill when HUD is hidden — NEVER traps user!
	show_hud_btn = Button.new()
	show_hud_btn.text = GameState.t("show_hud")
	show_hud_btn.position = Vector2(1110, 18)
	show_hud_btn.size = Vector2(150, 46)
	show_hud_btn.visible = false
	show_hud_btn.add_theme_stylebox_override("normal", _styled_panel(Color(0.95, 0.30, 0.55, 0.95)))
	show_hud_btn.pressed.connect(func(): _set_hud_hidden(false))
	add_child(show_hud_btn)

func _set_hud_hidden(hide_ui: bool) -> void:
	main_hud.visible = not hide_ui
	show_hud_btn.visible = hide_ui
	if hide_ui:
		_close_modal()
		GameState.toast("Tap top-right 'Show HUD' anytime to restore controls!")

func _build_editor_bar() -> void:
	editor_bar = PanelContainer.new()
	editor_bar.position = Vector2(310, 68)
	editor_bar.size = Vector2(660, 58)
	editor_bar.visible = false
	editor_bar.add_theme_stylebox_override("panel", _styled_panel(Color(0.05, 0.14, 0.24, 0.94)))
	add_child(editor_bar)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	editor_bar.add_child(hb)

	editor_target_lbl = Label.new()
	editor_target_lbl.text = "Tap any single button to Move & Resize"
	editor_target_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(editor_target_lbl)

	editor_slider = HSlider.new()
	editor_slider.min_value = 0.65
	editor_slider.max_value = 1.45
	editor_slider.step = 0.05
	editor_slider.value = 1.0
	editor_slider.custom_minimum_size = Vector2(150, 30)
	editor_slider.value_changed.connect(func(v: float):
		if selected_widget:
			selected_widget.scale = Vector2(v, v)
			var k: String = selected_widget.get_meta("hud_key")
			GameState.hud_layout[k] = {"x": selected_widget.position.x, "y": selected_widget.position.y, "s": v}
	)
	hb.add_child(editor_slider)

	var rst := Button.new(); rst.text = "↺ Reset"
	rst.pressed.connect(func():
		GameState.hud_layout.clear()
		for k in customizable_widgets:
			var w: Control = customizable_widgets[k]
			w.position = w.get_meta("orig_pos")
			w.scale = Vector2.ONE
		editor_slider.value = 1.0
		GameState.save_game()
	)
	var done := Button.new(); done.text = "✔ Save"
	done.pressed.connect(func():
		_set_hud_edit_mode(false)
		GameState.save_game()
		GameState.toast("✔ Custom HUD Saved!")
	)
	hb.add_child(rst); hb.add_child(done)

func _set_hud_edit_mode(on: bool) -> void:
	hud_editing = on
	editor_bar.visible = on
	if on:
		_close_modal()
		selected_widget = btn_act
		editor_target_lbl.text = "Selected: btn_act (Drag anywhere!)"
	for k in customizable_widgets:
		var w: Control = customizable_widgets[k]
		w.modulate = Color(0.6, 1.0, 0.85, 1.0) if on else Color.WHITE
	for c in menu_bar.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP

func _on_widget_gui_input(event: InputEvent, w: Control) -> void:
	if not hud_editing:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				selected_widget = w
				drag_widget = w
				drag_offset = mb.position
				editor_target_lbl.text = "Editing: %s" % String(w.get_meta("hud_key"))
				editor_slider.value = w.scale.x
			else:
				drag_widget = null
	elif event is InputEventMouseMotion and drag_widget == w:
		w.position += (event as InputEventMouseMotion).relative
		var k: String = w.get_meta("hud_key")
		GameState.hud_layout[k] = {"x": w.position.x, "y": w.position.y, "s": w.scale.x}
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			selected_widget = w
			drag_widget = w
			editor_target_lbl.text = "Editing: %s" % String(w.get_meta("hud_key"))
			editor_slider.value = w.scale.x
		else:
			drag_widget = null
	elif event is InputEventScreenDrag and drag_widget == w:
		w.position += (event as InputEventScreenDrag).relative
		var k: String = w.get_meta("hud_key")
		GameState.hud_layout[k] = {"x": w.position.x, "y": w.position.y, "s": w.scale.x}

func _apply_saved_hud_layout() -> void:
	for k in GameState.hud_layout:
		if customizable_widgets.has(k):
			var w: Control = customizable_widgets[k]
			var d: Dictionary = GameState.hud_layout[k]
			w.position = Vector2(float(d.get("x", w.position.x)), float(d.get("y", w.position.y)))
			var sc := float(d.get("s", 1.0))
			w.scale = Vector2(sc, sc)

func _build_modals() -> void:
	modal_overlay = ColorRect.new()
	modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_overlay.color = Color(0.02, 0.03, 0.07, 0.72)
	modal_overlay.visible = false
	add_child(modal_overlay)

	modal_settings = _create_modal_win("⚙️ Settings & HUD Layout")
	modal_guide = _create_modal_win("📖 Game Guide")
	modal_shop = _create_modal_win("🛍️ Car Showroom & Vehicles")
	modal_quests = _create_modal_win("📜 Missions & Quests")
	modal_map = _create_modal_win("🗺️ 2km×2km World Map & Fast Travel")

	_fill_settings_modal()
	_fill_guide_modal()

func _create_modal_win(title_txt: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, 480)
	p.position = Vector2(260, 110)
	p.size = Vector2(760, 480)
	p.visible = false
	p.add_theme_stylebox_override("panel", _styled_panel(Color(0.07, 0.10, 0.19, 0.96)))
	add_child(p)

	var vb := VBoxContainer.new()
	vb.name = "Box"
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)

	var head := HBoxContainer.new()
	var lbl := Label.new(); lbl.text = title_txt; lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 20)
	var xb := Button.new(); xb.text = "✕"; xb.custom_minimum_size = Vector2(48, 38)
	xb.pressed.connect(_close_modal)
	head.add_child(lbl); head.add_child(xb)
	vb.add_child(head)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	var inner := VBoxContainer.new()
	inner.name = "Body"
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	return p

func _modal_body(p: PanelContainer) -> VBoxContainer:
	return p.get_node("Box").get_child(1).get_node("Body") as VBoxContainer

func _open_modal(p: PanelContainer) -> void:
	_close_modal()
	modal_overlay.visible = true
	p.visible = true
	active_modal = p

func _close_modal() -> void:
	modal_overlay.visible = false
	if active_modal:
		active_modal.visible = false
		active_modal = null

func _fill_settings_modal() -> void:
	var body := _modal_body(modal_settings)
	var row1 := HBoxContainer.new()
	var l1 := Label.new(); l1.text = "Language:"; l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ur := Button.new(); ur.text = "Roman Urdu"; ur.pressed.connect(func(): GameState.settings["lang"] = "ur"; GameState.emit_signal("language_changed"); GameState.save_game())
	var en := Button.new(); en.text = "English"; en.pressed.connect(func(): GameState.settings["lang"] = "en"; GameState.emit_signal("language_changed"); GameState.save_game())
	row1.add_child(l1); row1.add_child(ur); row1.add_child(en)
	body.add_child(row1)

	var row2 := HBoxContainer.new()
	var l2 := Label.new(); l2.text = "Custom HUD Layout (PUBG Style):"; l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ed := Button.new(); ed.text = "Customize Each Button"; ed.pressed.connect(func(): _set_hud_edit_mode(true))
	row2.add_child(l2); row2.add_child(ed)
	body.add_child(row2)

	var row3 := HBoxContainer.new()
	var l3 := Label.new(); l3.text = "Day / Night Cycle:"; l3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in ["slow", "day", "sunset", "night"]:
		var mb := Button.new(); mb.text = m.capitalize()
		var mode: String = m
		mb.pressed.connect(func(): GameState.settings["day_mode"] = mode; GameState.save_game())
		row3.add_child(mb)
	body.add_child(row3)

func _fill_guide_modal() -> void:
	var body := _modal_body(modal_guide)
	for c in body.get_children(): c.queue_free()
	var lbl := Label.new()
	lbl.text = GameState.t("guide_body")
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lbl.add_theme_font_size_override("font_size", 16)
	body.add_child(lbl)

func _refresh_language() -> void:
	show_hud_btn.text = GameState.t("show_hud")
	_fill_guide_modal()

func _open_shop() -> void:
	var body := _modal_body(modal_shop)
	for c in body.get_children(): c.queue_free()
	for v in GameState.VEHICLES:
		var hb := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s (Speed %.0f)" % [v["name"], v["speed"]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var owned: bool = v["id"] in GameState.owned_vehicles
		var btn := Button.new()
		btn.text = "Ride / Drive" if owned else ("Buy %d 🪙" % v["price"])
		var vid: String = v["id"]
		var price: int = v["price"]
		btn.pressed.connect(func():
			if vid in GameState.owned_vehicles:
				_close_modal()
				if player_ref: player_ref.set_mount(vid)
			elif GameState.coins >= price:
				GameState.add_coins(-price)
				GameState.owned_vehicles.append(vid)
				GameState.save_game()
				_close_modal()
				if player_ref: player_ref.set_mount(vid)
			else:
				GameState.toast("Coins kam hain! Home TV Games ya Boss fight se kamayein!")
		)
		hb.add_child(lbl); hb.add_child(btn)
		body.add_child(hb)
	_open_modal(modal_shop)

func _open_quests() -> void:
	var body := _modal_body(modal_quests)
	for c in body.get_children(): c.queue_free()
	var is_ur: bool = GameState.settings.get("lang", "ur") == "ur"
	for q in GameState.QUESTS:
		var hb := HBoxContainer.new()
		var cur: int = int(GameState.stats.get(q["key"], 0))
		var need: int = q["need"]
		var claimed: bool = q["id"] in GameState.claimed_quests
		var lbl := Label.new()
		var title: String = q["title_ur"] if is_ur else q["title_en"]
		var desc: String = q["desc_ur"] if is_ur else q["desc_en"]
		lbl.text = "%s (%d/%d)\n%s (+%d 🪙)" % [title, mini(cur, need), need, desc, q["coins"]]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn := Button.new()
		btn.text = "Done ✓" if claimed else ("Claim!" if cur >= need else "Active")
		var qdata: Dictionary = q
		btn.pressed.connect(func():
			if not (qdata["id"] in GameState.claimed_quests) and int(GameState.stats.get(qdata["key"], 0)) >= qdata["need"]:
				GameState.claimed_quests.append(qdata["id"])
				GameState.add_coins(qdata["coins"])
				GameState.gain_xp(qdata["xp"])
				GameState.toast("🏆 Claimed +%d 🪙!" % qdata["coins"])
				_open_quests()
		)
		hb.add_child(lbl); hb.add_child(btn)
		body.add_child(hb)
	_open_modal(modal_quests)

func _open_map() -> void:
	var body := _modal_body(modal_map)
	for c in body.get_children(): c.queue_free()
	var is_ur: bool = GameState.settings.get("lang", "ur") == "ur"
	for wp in GameState.WAYPOINTS:
		var hb := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "💠 " + (wp["name_ur"] if is_ur else wp["name_en"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn := Button.new(); btn.text = "⚡ Fast Travel"
		var pos: Vector3 = wp["pos"]
		btn.pressed.connect(func():
			_close_modal()
			emit_signal("teleport_requested", pos)
		)
		hb.add_child(lbl); hb.add_child(btn)
		body.add_child(hb)
	_open_modal(modal_map)

func _do_context_action() -> void:
	match current_action_id:
		"enter_home": GameState.emit_signal("interior_toggled", true)
		"exit_home": GameState.emit_signal("interior_toggled", false)
		"sleep_bed":
			if player_ref and interior_ref:
				player_ref.enter_pose("lie", interior_ref.bed_pos, PI * 0.5)
				GameState.hp = GameState.max_hp
				GameState.stamina = 100.0
				GameState.toast("🛏️ Resting on Bed! HP & Stamina Full!")
		"sit_sofa":
			if player_ref and interior_ref:
				player_ref.enter_pose("sit", interior_ref.sofa_pos, 0.0)
				GameState.toast("🛋️ Sitting on Sofa!")
		"play_tv":
			if arcade_ref: arcade_ref.open_arcade("racer")
		"cook_kitchen":
			GameState.inv["cooked"] = int(GameState.inv.get("cooked", 0)) + 1
			GameState.hp = minf(GameState.max_hp, GameState.hp + 25)
			GameState.hunger = 100.0
			GameState.toast("🍳 Cooked Fresh Meal! Hunger 100%!")
		"stand_up":
			if player_ref: player_ref.stand_up()
		"open_shop":
			_open_shop()
		_:
			emit_signal("action_triggered")

func update_joystick_visual(vec: Vector2) -> void:
	joy_knob.position = Vector2(60, 60) + vec * 52.0

func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_lbl.visible = false

	if not player_ref: return
	var p := (player_ref as Node3D).global_position
	var biome := "🏡 Villa Interior" if GameState.in_interior else WorldUtil.get_biome_id(p.x, p.z).capitalize()
	clock_lbl.text = "%s • Day %d • %02d:00" % [biome, GameState.day_count, int(GameState.clock_hour)]
	stats_lbl.text = "Lv.%d • ❤️ %d • 🪙 %d • 🪵 %d" % [GameState.level, int(GameState.hp), GameState.coins, int(GameState.inv.get("wood", 0))]

	# Detect nearest context action
	current_action_id = "attack"
	btn_act.text = "⚔️ Attack"
	if GameState.in_interior and interior_ref:
		if GameState.pose_mode in ["sit", "lie"]:
			current_action_id = "stand_up"; btn_act.text = GameState.t("stand_up")
		elif p.distance_to(interior_ref.bed_pos) < 3.0:
			current_action_id = "sleep_bed"; btn_act.text = GameState.t("sleep_bed")
		elif p.distance_to(interior_ref.sofa_pos) < 3.0:
			current_action_id = "sit_sofa"; btn_act.text = GameState.t("sit_sofa")
		elif p.distance_to(interior_ref.tv_pos) < 3.2:
			current_action_id = "play_tv"; btn_act.text = GameState.t("play_tv")
		elif p.distance_to(interior_ref.kitchen_pos) < 3.2:
			current_action_id = "cook_kitchen"; btn_act.text = GameState.t("cook_kitchen")
		elif p.distance_to(interior_ref.exit_pos) < 3.4:
			current_action_id = "exit_home"; btn_act.text = GameState.t("exit_home")
	else:
		var villa_door := Vector3(180.0, WorldUtil.terrain_height(180.0, -140.0), -133.0)
		var showroom := Vector3(-140.0, 2.0, -146.0)
		if p.distance_to(villa_door) < 7.5:
			current_action_id = "enter_home"; btn_act.text = GameState.t("enter_home")
		elif p.distance_to(showroom) < 8.5:
			current_action_id = "open_shop"; btn_act.text = GameState.t("open_shop")
