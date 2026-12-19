extends Node3D

var hp: int = 2
var respawn: float = 0.0

func hit_harvest() -> void:
	if respawn > 0.0:
		return
	hp -= 1
	GameState.toast("🪵 Hit! (%d)" % max(hp, 0))
	if hp <= 0:
		respawn = 25.0
		visible = false
		GameState.inv["wood"] = int(GameState.inv.get("wood", 0)) + 2
		GameState.inv["berry"] = int(GameState.inv.get("berry", 0)) + 1
		GameState.stats["wood"] = int(GameState.stats.get("wood", 0)) + 2
		GameState.add_coins(18)
		GameState.gain_xp(20)
		GameState.toast("+2 🪵 +18 🪙!")

func _process(delta: float) -> void:
	if respawn > 0.0:
		respawn -= delta
		if respawn <= 0.0:
			hp = 2
			visible = true
