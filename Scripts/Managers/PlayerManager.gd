extends Node
@export var player_resource_path := "res://Resources/player.tres"
var player: PlayerResource

func _ready() -> void:
	player = load(player_resource_path).duplicate(true)

func get_player_node() -> Node:
	return get_tree().get_first_node_in_group("Player")

func add_xp(amount: int) -> void:
	if amount <= 0:
		return

	player.experience += amount

	while player.experience >= player.xp_to_next_level:
		player.experience -= player.xp_to_next_level
		player.level += 1
		player.xp_to_next_level = maxi(1, ceili(player.xp_to_next_level * player.xp_growth_rate))

func save_player() -> Dictionary:
	return {
		"id": player.id,
		"name": player.name,
		"level": player.level,
		"experience": player.experience,
		"xp_to_next_level": player.xp_to_next_level,
		"xp_growth_rate": player.xp_growth_rate
	}

func load_player(data: Dictionary) -> void:
	for key in data:
		player.set(key, data[key])

func stamina_snapshot() -> Dictionary:
	return {"day": player.day, "stamina": player.stamina, "food_restored": player.food_restored}

func restore_stamina(data: Dictionary) -> void:
	player.day = int(data.day)
	player.stamina = int(data.stamina)
	player.food_restored = int(data.food_restored)
