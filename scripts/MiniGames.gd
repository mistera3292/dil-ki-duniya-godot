extends Control

# Self-contained TV Arcade Mini-Games Modal:
# 1. Street Rush Racer (+120 Coins)
# 2. Sakura Rhythm Beat (+100 Coins)
# 3. Paradise Quiz (+45 Coins / answer)

var panel: PanelContainer
var tabs: TabContainer
var racer_board: Control
var rhythm_board: Control
var quiz_box: VBoxContainer

# Street Rush state
var racer_active := false
var racer_lane := 1
var racer_time := 0.0
var racer_score := 0
var racer_items: Array = [] # {lane, y, kind}
var racer_lbl: Label

# Rhythm Beat state
var beat_active := false
var beat_time := 0.0
var beat_score := 0
var beat_notes: Array = [] # {lane, y}
var beat_lbl: Label

var quiz_idx := 0
const QUIZ_Q := [
	{"q": "Neo-Sakura City mein Sports Car kahan se khareed sakte hain?", "opts": ["Car Showroom & Shop", "Jungle Trees", "Bed Room", "Ocean"], "a": 0},
	{"q": "Ghar ke andar Bed par letne se kya hota hai?", "opts": ["Coins khatam", "HP & Stamina Full!", "Night ho jati hai", "Game restart"], "a": 1},
	{"q": "Hawa mein Paraglider kholne ke liye kya dabate hain?", "opts": ["Jump button 2x (Mid-air)", "Eye button", "Settings", "Kitchen"], "a": 0},
	{"q": "Orc Boss kis ilaqe mein milta hai?", "opts": ["Crash Beach", "Abyssal Boss Peak", "Sofa", "Kitchen"], "a": 1}
]

func _ready() -> void:
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.09, 0.78)
	add_child(dim)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 470)
	panel.set_anchors_preset(PRESET_CENTER)
	panel.offset_left = -390
	panel.offset_right = 390
	panel.offset_top = -235
	panel.offset_bottom = 235
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "🕹️ Home TV Arcade — Jeeto & Coins Kamao!"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	var close_btn := Button.new()
	close_btn.text = "✕ Close"
	close_btn.custom_minimum_size = Vector2(96, 40)
	close_btn.pressed.connect(close_arcade)
	head.add_child(title)
	head.add_child(close_btn)
	vbox.add_child(head)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(tabs)

	_build_racer_tab()
	_build_rhythm_tab()
	_build_quiz_tab()

func open_arcade(tab_name: String = "") -> void:
	visible = true
	if tab_name == "racer": tabs.current_tab = 0
	elif tab_name == "rhythm": tabs.current_tab = 1
	elif tab_name == "quiz": tabs.current_tab = 2

func close_arcade() -> void:
	racer_active = false
	beat_active = false
	visible = false

func _build_racer_tab() -> void:
	var root := VBoxContainer.new()
	root.name = "🏎️ Street Rush (+120 🪙)"
	tabs.add_child(root)

	var top := HBoxContainer.new()
	racer_lbl = Label.new()
	racer_lbl.text = "Coins & Cars dodge karo! Start dabao!"
	racer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var start_b := Button.new()
	start_b.text = "▶ Start Race (18s)"
	start_b.pressed.connect(func():
		racer_active = true
		racer_time = 18.0
		racer_score = 0
		racer_lane = 1
		racer_items.clear()
	)
	top.add_child(racer_lbl)
	top.add_child(start_b)
	root.add_child(top)

	racer_board = Control.new()
	racer_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	racer_board.draw.connect(_draw_racer)
	root.add_child(racer_board)

	var ctrls := HBoxContainer.new()
	ctrls.alignment = BoxContainer.ALIGNMENT_CENTER
	var bl := Button.new(); bl.text = "⬅️ Left Lane"; bl.custom_minimum_size = Vector2(180, 48)
	bl.pressed.connect(func(): racer_lane = maxi(0, racer_lane - 1))
	var br := Button.new(); br.text = "Right Lane ➡️"; br.custom_minimum_size = Vector2(180, 48)
	br.pressed.connect(func(): racer_lane = mini(2, racer_lane + 1))
	ctrls.add_child(bl); ctrls.add_child(br)
	root.add_child(ctrls)

func _build_rhythm_tab() -> void:
	var root := VBoxContainer.new()
	root.name = "🎵 Rhythm Beat (+100 🪙)"
	tabs.add_child(root)

	var top := HBoxContainer.new()
	beat_lbl = Label.new()
	beat_lbl.text = "Notes neeche gold line par aayein toh Tap karein!"
	beat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var start_b := Button.new()
	start_b.text = "▶ Play Song (18s)"
	start_b.pressed.connect(func():
		beat_active = true
		beat_time = 18.0
		beat_score = 0
		beat_notes.clear()
	)
	top.add_child(beat_lbl)
	top.add_child(start_b)
	root.add_child(top)

	rhythm_board = Control.new()
	rhythm_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rhythm_board.draw.connect(_draw_rhythm)
	root.add_child(rhythm_board)

	var pads := HBoxContainer.new()
	pads.alignment = BoxContainer.ALIGNMENT_CENTER
	var icons := ["💖 1", "🌸 2", "⭐ 3", "⚡ 4"]
	for i in 4:
		var pb := Button.new()
		pb.text = icons[i]
		pb.custom_minimum_size = Vector2(150, 52)
		var lane := i
		pb.pressed.connect(func(): _tap_rhythm(lane))
		pads.add_child(pb)
	root.add_child(pads)

func _build_quiz_tab() -> void:
	quiz_box = VBoxContainer.new()
	quiz_box.name = "💘 Paradise Quiz (+45 🪙)"
	quiz_box.add_theme_constant_override("separation", 10)
	tabs.add_child(quiz_box)
	_render_quiz()

func _render_quiz() -> void:
	for c in quiz_box.get_children():
		c.queue_free()
	var item: Dictionary = QUIZ_Q[quiz_idx % QUIZ_Q.size()]
	var ql := Label.new()
	ql.text = "Q%d: %s" % [(quiz_idx % QUIZ_Q.size()) + 1, item["q"]]
	ql.autowrap_mode = TextServer.AUTOWRAP_WORD
	ql.add_theme_font_size_override("font_size", 18)
	quiz_box.add_child(ql)
	for i in item["opts"].size():
		var b := Button.new()
		b.text = item["opts"][i]
		b.custom_minimum_size = Vector2(0, 48)
		var chosen: int = i
		b.pressed.connect(func():
			if chosen == item["a"]:
				GameState.add_coins(45)
				GameState.stats["arcade_wins"] = int(GameState.stats.get("arcade_wins", 0)) + 1
				GameState.gain_xp(30)
				GameState.toast("✅ Sahi Jawaab! +45 🪙!")
			else:
				GameState.toast("❌ Galat jawaab, agla try karein!")
			quiz_idx += 1
			_render_quiz()
		)
		quiz_box.add_child(b)

func _tap_rhythm(lane: int) -> void:
	if not beat_active: return
	var h := rhythm_board.size.y
	for i in range(beat_notes.size() - 1, -1, -1):
		var n: Dictionary = beat_notes[i]
		if n["lane"] == lane and absf(n["y"] - (h - 32.0)) < 46.0:
			beat_score += 10
			beat_notes.remove_at(i)
			return

func _process(delta: float) -> void:
	if not visible: return
	if racer_active:
		racer_time -= delta
		if randf() < delta * 2.6:
			racer_items.append({"lane": randi() % 3, "y": -20.0, "kind": "coin" if randf() < 0.65 else "block"})
		var h := racer_board.size.y
		for i in range(racer_items.size() - 1, -1, -1):
			var it: Dictionary = racer_items[i]
			it["y"] += 190.0 * delta
			if it["lane"] == racer_lane and absf(it["y"] - (h - 36.0)) < 26.0:
				if it["kind"] == "coin": racer_score += 15
				else: racer_score = maxi(0, racer_score - 10)
				racer_items.remove_at(i)
			elif it["y"] > h + 20.0:
				racer_items.remove_at(i)
		racer_lbl.text = "Time: %.1fs • Score: %d" % [maxf(0, racer_time), racer_score]
		racer_board.queue_redraw()
		if racer_time <= 0.0:
			racer_active = false
			var prize := clampi(racer_score, 30, 120)
			GameState.add_coins(prize)
			GameState.stats["arcade_wins"] = int(GameState.stats.get("arcade_wins", 0)) + 1
			GameState.gain_xp(45)
			GameState.toast("🏎️ Race Complete! +%d 🪙" % prize)

	if beat_active:
		beat_time -= delta
		if randf() < delta * 2.3:
			beat_notes.append({"lane": randi() % 4, "y": -15.0})
		var bh := rhythm_board.size.y
		for i in range(beat_notes.size() - 1, -1, -1):
			beat_notes[i]["y"] += 175.0 * delta
			if beat_notes[i]["y"] > bh + 20.0:
				beat_notes.remove_at(i)
		beat_lbl.text = "Time: %.1fs • Score: %d" % [maxf(0, beat_time), beat_score]
		rhythm_board.queue_redraw()
		if beat_time <= 0.0:
			beat_active = false
			var prize := clampi(beat_score, 25, 100)
			GameState.add_coins(prize)
			GameState.stats["arcade_wins"] = int(GameState.stats.get("arcade_wins", 0)) + 1
			GameState.gain_xp(40)
			GameState.toast("🎵 Rhythm Win! +%d 🪙" % prize)

func _draw_racer() -> void:
	var sz := racer_board.size
	racer_board.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.11, 0.13, 0.19))
	var lw := sz.x / 3.0
	for l in 3:
		racer_board.draw_rect(Rect2(l * lw + 6, 0, lw - 12, sz.y), Color(0.18, 0.21, 0.28))
	for it in racer_items:
		var cx: float = float(it["lane"]) * lw + lw * 0.5
		var col := Color(1.0, 0.85, 0.2) if it["kind"] == "coin" else Color(0.95, 0.28, 0.35)
		racer_board.draw_circle(Vector2(cx, float(it["y"])), 15.0, col)
	var px: float = racer_lane * lw + lw * 0.5
	racer_board.draw_rect(Rect2(px - 22, sz.y - 52, 44, 34), Color(0.22, 0.90, 0.78))

func _draw_rhythm() -> void:
	var sz := rhythm_board.size
	rhythm_board.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.10, 0.07, 0.18))
	var lw := sz.x / 4.0
	rhythm_board.draw_line(Vector2(0, sz.y - 32), Vector2(sz.x, sz.y - 32), Color(1.0, 0.82, 0.25), 3.0)
	for n in beat_notes:
		var cx: float = float(n["lane"]) * lw + lw * 0.5
		rhythm_board.draw_circle(Vector2(cx, float(n["y"])), 16.0, Color(0.98, 0.42, 0.75))
