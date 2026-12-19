extends Node

signal stats_changed
signal language_changed
signal hud_layout_changed
signal toast_requested(msg: String)
signal interior_toggled(inside: bool)
signal prompt_changed(text: String, action_id: String)
signal arcade_requested(tab: String)

const SAVE_PATH := "user://dilkiduniya_godot_v1.json"

var player_name: String = "Humsafar"
var gender: String = "boy" # "boy" | "girl"
var in_interior: bool = false
var pose_mode: String = "normal" # "normal" | "sit" | "lie" | "drive" | "ride"
var mounted_kind: String = "" # "" | "car_sports" | "car_suv" | "horse"

var coins: int = 240
var wishes: int = 3
var xp: int = 0
var level: int = 1
var hp: float = 100.0
var max_hp: float = 100.0
var stamina: float = 100.0
var hunger: float = 100.0
var thirst: float = 100.0

var day_count: int = 1
var clock_hour: float = 10.5
var house_level: int = 1

var saved_outside_pos: Vector3 = Vector3(-60.0, 3.0, 20.0)
var inv: Dictionary = {"wood": 6, "stone": 4, "berry": 4, "crystal": 0, "cooked": 1, "smoothie": 1}
var owned_vehicles: Array = ["horse"]
var unlocked_wps: Array = []
var claimed_quests: Array = []
var stats: Dictionary = {
	"enemies": 0,
	"wood": 0,
	"crystals": 0,
	"entered_home": 0,
	"arcade_wins": 0,
	"drove_car": 0
}

var settings: Dictionary = {
	"lang": "ur",
	"day_mode": "slow", # "slow" | "day" | "sunset" | "night"
	"gfx": "high", # "high" | "battery"
	"cam_sens": 0.0055,
	"hud_visible": true
}

# Individual PUBG-style per-control positions & scales
var hud_layout: Dictionary = {}

const WAYPOINTS := [
	{"id": "wp_city", "name_en": "Neo-Sakura Plaza", "name_ur": "Neo-Sakura City Chowk", "pos": Vector3(-148, 2.0, -148)},
	{"id": "wp_villa", "name_en": "Couple Villa", "name_ur": "Blossom Villa Ghar", "pos": Vector3(180, 3.6, -126)},
	{"id": "wp_beach", "name_en": "Harbor Beach", "name_ur": "Crash Beach Pier", "pos": Vector3(-100, 1.0, 280)},
	{"id": "wp_forest", "name_en": "Emerald Meadow", "name_ur": "Whispering Jungle", "pos": Vector3(260, 3.0, 260)},
	{"id": "wp_peaks", "name_en": "Abyssal Boss Peak", "name_ur": "Orc Boss Pahad", "pos": Vector3(520, 11.5, -180)}
]

const VEHICLES := [
	{"id": "horse", "name": "🐎 Golden Stallion Horse", "price": 0, "speed": 20.0},
	{"id": "car_sports", "name": "🏎️ Crimson Sports Car", "price": 380, "speed": 30.0},
	{"id": "car_suv", "name": "🚙 Luxury Adventure SUV", "price": 520, "speed": 32.0}
]

const QUESTS := [
	{"id": "q_city", "title_en": "Explore City & Fight", "title_ur": "City & Boss Fight", "desc_en": "Defeat 2 Ruins Guards/Orcs", "desc_ur": "2 Enemies ko harao", "key": "enemies", "need": 2, "coins": 140, "xp": 60},
	{"id": "q_home", "title_en": "Step Inside Your Villa", "title_ur": "Ghar ke Andar Jao", "desc_en": "Walk inside Couple Villa & rest on Bed/Sofa", "desc_ur": "Villa ke andar ja kar Bed/Sofa use karo", "key": "entered_home", "need": 1, "coins": 120, "xp": 50},
	{"id": "q_arcade", "title_en": "Win Home TV Games", "title_ur": "TV Mini-Games Jeeto", "desc_en": "Win 2 Home Arcade Games for Coins", "desc_ur": "TV par 2 Mini-Games jeet kar Coins kamao", "key": "arcade_wins", "need": 2, "coins": 200, "xp": 90},
	{"id": "q_drive", "title_en": "Buy & Drive a Car", "title_ur": "Sports Car Chalao", "desc_en": "Buy Sports Car/SUV & Drive it", "desc_ur": "Bazaar se Car khareed kar chalao", "key": "drove_car", "need": 1, "coins": 250, "xp": 120},
	{"id": "q_wood", "title_en": "Gather Wood & Gems", "title_ur": "Lakdi aur Gems Jama", "desc_en": "Collect 5 Timber Wood", "desc_ur": "5 Timber Wood trees se kaato", "key": "wood", "need": 5, "coins": 130, "xp": 55}
]

const STRINGS := {
	"ur": {
		"play": "🏝️ Adventure Shuru Karein",
		"choose_char": "Apna 3D Anime Hero Chunein:",
		"guide_title": "📖 Game Chalane ka Mukammal Tareeqa",
		"guide_body": "1) MOVEMENT & COMBO: Left Joystick se chalein, Jump (⬆️), Dash/Roll (💨), Glide (🪂 hawa mein dubara Jump), aur Attack (⚔️) ko ek saath use kar sakte hain!\n\n2) CARS & HORSE: Neeche Mount (🐎/🏎️) button se Horse/Car bulayein, ya Street Showroom par khadi Car mein baithein!\n\n3) GHAR KE ANDAR & MINI-GAMES: Blossom Villa (🏡) ke darwaze par 'Enter Home' dabayein. Andar Bed par let kar HP full karein, Sofa par baithein, Kitchen mein pakayein, aur Gaming TV par Racing/Rhythm/Quiz khel kar Coins (🪙) kamayein!\n\n4) CUSTOM HUD & EYE (👁️): Settings -> Customize HUD se screen ka har button akela pakad kar move aur chhota/bada karein! Eye (👁️) dabane par upar corner mein wapas laane ka button hamesha rahega.",
		"settings_title": "⚙️ Settings & Custom HUD",
		"show_hud": "👁️ HUD Wapas",
		"enter_home": "🏡 Ghar Ke Andar",
		"exit_home": "🚪 Bahar Niklein",
		"sleep_bed": "🛏️ Bed Par Letein (Heal)",
		"sit_sofa": "🛋️ Sofa Par Baithein",
		"play_tv": "🕹️ TV Mini-Games (Earn 🪙)",
		"cook_kitchen": "🍳 Kitchen Cooking",
		"stand_up": "🧍 Khade Hon",
		"open_shop": "🛍️ Car Showroom & Bazaar"
	},
	"en": {
		"play": "🏝️ Start 3D Adventure",
		"choose_char": "Choose Your Clothed 3D Hero:",
		"guide_title": "📖 Complete Controls & Gameplay Guide",
		"guide_body": "1) MOVEMENT & COMBO: Move with Left Joystick, press Jump (⬆️), Dodge Roll (💨), Glider (🪂 mid-air Jump), and Sword Combo (⚔️) smoothly together!\n\n2) DRIVE CARS & RIDE HORSE: Tap Mount (🐎/🏎️) to summon your Horse or Sports Car, or enter parked vehicles in Neo-Sakura City!\n\n3) ENTERABLE VILLA & MINI-GAMES: Walk to your Villa door and tap 'Enter Home'. Sleep on the Bed to heal, Sit on the Sofa, Cook in the Kitchen, and play TV Arcade Mini-Games (Street Rush Racer, Rhythm Beat, Quiz) to earn Coins!\n\n4) PUBG CUSTOM HUD & EYE BUTTON: Open Settings -> Customize HUD to drag and resize every button individually! Hiding HUD leaves a guaranteed Show HUD button in the corner.",
		"settings_title": "⚙️ Settings & Custom HUD",
		"show_hud": "👁️ Show HUD",
		"enter_home": "🏡 Enter Home",
		"exit_home": "🚪 Exit Outside",
		"sleep_bed": "🛏️ Sleep on Bed (Heal)",
		"sit_sofa": "🛋️ Sit on Sofa",
		"play_tv": "🕹️ Play TV Games (Earn 🪙)",
		"cook_kitchen": "🍳 Cook Meal",
		"stand_up": "🧍 Stand Up",
		"open_shop": "🛍️ Car Showroom & Shop"
	}
}

func t(key: String) -> String:
	var lang: String = settings.get("lang", "ur")
	return STRINGS.get(lang, STRINGS["ur"]).get(key, key)

func _ready() -> void:
	load_game()

func toast(msg: String) -> void:
	emit_signal("toast_requested", msg)

func add_coins(amt: int) -> void:
	coins += amt
	emit_signal("stats_changed")
	save_game()

func gain_xp(amt: int) -> void:
	xp += amt
	var need := level * 100
	if xp >= need:
		xp -= need
		level += 1
		max_hp += 15.0
		hp = max_hp
		wishes += 1
		toast("🎉 Level Up! Lv.%d (+1 🌠 Wish!)" % level)
	emit_signal("stats_changed")

func save_game() -> void:
	var data := {
		"player_name": player_name,
		"gender": gender,
		"coins": coins,
		"wishes": wishes,
		"xp": xp,
		"level": level,
		"house_level": house_level,
		"inv": inv,
		"owned_vehicles": owned_vehicles,
		"unlocked_wps": unlocked_wps,
		"claimed_quests": claimed_quests,
		"stats": stats,
		"settings": settings,
		"hud_layout": hud_layout
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		player_name = parsed.get("player_name", player_name)
		gender = parsed.get("gender", gender)
		coins = int(parsed.get("coins", coins))
		wishes = int(parsed.get("wishes", wishes))
		xp = int(parsed.get("xp", xp))
		level = int(parsed.get("level", level))
		house_level = int(parsed.get("house_level", house_level))
		if parsed.has("inv"):
			inv.merge(parsed["inv"], true)
		if parsed.has("owned_vehicles"):
			owned_vehicles = parsed["owned_vehicles"]
		if parsed.has("unlocked_wps"):
			unlocked_wps = parsed["unlocked_wps"]
		if parsed.has("claimed_quests"):
			claimed_quests = parsed["claimed_quests"]
		if parsed.has("stats"):
			stats.merge(parsed["stats"], true)
		if parsed.has("settings"):
			settings.merge(parsed["settings"], true)
			settings["hud_visible"] = true
		if parsed.has("hud_layout"):
			hud_layout = parsed["hud_layout"]
