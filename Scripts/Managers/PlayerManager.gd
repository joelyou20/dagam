extends Node
@export var player_resource_path := "res://Resources/player.tres"
var player: PlayerResource

func _ready() -> void:
	player = _starting_player().duplicate(true)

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
	return _progress_snapshot(player)

func _starting_player() -> PlayerResource:
	return load(player_resource_path) as PlayerResource

func starting_player_snapshot() -> Dictionary:
	return _progress_snapshot(_starting_player())

func _progress_snapshot(state: PlayerResource) -> Dictionary:
	return {
		"id": state.id,
		"name": state.name,
		"level": state.level,
		"experience": state.experience,
		"xp_to_next_level": state.xp_to_next_level,
		"xp_growth_rate": state.xp_growth_rate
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

func rest() -> Dictionary:
	return AlchemyManager.apply_and_save(_advance_day)

func _advance_day() -> Dictionary:
	player.day += 1
	AlchemyManager.expire_zone_sources(player.day)
	PlayerStamina.new(player).reset_day()

	return {"ok": true}

func consume_food(card: CardResource) -> Dictionary:
	return AlchemyManager.apply_and_save(consume_food_during_card_action.bind(card))


## The card action owns the save so food and its consumed card commit together.

func consume_food_during_card_action(card: CardResource) -> Dictionary:
	return PlayerStamina.new(player).eat(card, func(): return AlchemyManager.spend_cards(card.id))
