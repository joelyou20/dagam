extends RefCounted
## Compatibility adapter for old saves. Domain operations live in dedicated systems.
const Transformation = preload("res://Scripts/Alchemy/TransformationRules.gd")
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
const REGION = preload("res://Resources/Alchemy/meadow_region.tres")
const MAX_STAMINA = Stamina.MAX_STAMINA
const TRANSFORM_COST = Stamina.TRANSFORM_COST
const HOLD_SECONDS = Transformation.HOLD_SECONDS
const TAP_SECONDS = Transformation.TAP_SECONDS
const FOOD_DAILY_CAP = Stamina.FOOD_DAILY_CAP
var state: Dictionary = fresh()
var region: Resource = REGION
var crop: Resource = preload("res://Resources/Alchemy/carrot_crop.tres")

static func fresh(configuration: Resource = REGION) -> Dictionary:
	return {
		"day": 1,
		"serial": 0,
		"seeds": 6,
		"stamina": MAX_STAMINA,
		"food_restored": 0,
		"plots": configuration.plot_positions.map(func(_point): return {}),
		"request_accepted": false,
		"request_done": false,
		"puzzle_done": false,
		"rival_won": false
	}

func advance() -> Dictionary:
	state.day += 1
	Stamina.new(state).reset_day()

	return {
		"ok": true, "message": "A new day. Your crops have grown and fresh wildlife has arrived."
	}

func prepare(index: int, manager: Node) -> Dictionary:
	return farming().prepare(index, manager)

func plant(index: int) -> Dictionary:
	return farming().plant(index)

func harvest(index: int, as_card: bool, manager: Node) -> Dictionary:
	return farming().harvest(index, as_card, manager)

func eat(definition: String, manager: Node) -> Dictionary:
	return Stamina.new(state).eat(definition, manager)

func deliver(manager: Node) -> Dictionary:
	return delivery().complete(manager, state)

func claim_puzzle(manager: Node) -> Dictionary:
	return region.puzzle.claim(manager, state)

func finish_duel(won: bool) -> Dictionary:
	return region.rival_reward.claim(state, won)

func ready(index: int) -> bool:
	return farming().ready(index)

func natural_id(entry: Dictionary) -> String:
	return (
		entry.id
		+ (
			"/day-" + str(int(state.day))
			if entry.item in region.renewable_items and state.day > 1
			else ""
		)
	)

func valid(data: Variant) -> bool:
	if (
		not data is Dictionary
		or not data.get("plots") is Array
		or data.plots.size() != region.plot_positions.size()
	):
		return false

	for key in ["day", "serial", "seeds", "stamina", "food_restored"]:
		var number = data.get(key, {"stamina": MAX_STAMINA, "food_restored": 0}.get(key))

		if (
			not (number is int or number is float)
			or not is_finite(float(number))
			or number < 0
			or int(number) != number
		):
			return false

	if not data.plots.all(func(plot): return _valid_plot(plot, int(data.day), int(data.serial))):
		return false

	for key in ["request_accepted", "request_done", "puzzle_done", "rival_won"]:
		if not data.get(key) is bool:
			return false

	return (
		data.day >= 1
		and data.get("stamina", MAX_STAMINA) <= MAX_STAMINA
		and data.get("food_restored", 0) <= FOOD_DAILY_CAP
	)

func _valid_plot(plot: Variant, day: int, serial: int) -> bool:
	if not plot is Dictionary:
		return false

	if plot.is_empty():
		return true

	if plot.get("prepared") != true:
		return false

	if not plot.has("planted"):
		return not plot.has("crop")

	var planted = plot.planted
	var crop_id = plot.get("crop")

	return (
		(planted is int or planted is float)
		and is_finite(float(planted))
		and planted >= 1
		and planted <= day
		and planted == int(planted)
		and crop_id is String
		and crop_id.begins_with("crop/" + self.crop.item_id + "/")
		and crop_id.trim_prefix("crop/" + self.crop.item_id + "/").is_valid_int()
		and int(crop_id.trim_prefix("crop/" + self.crop.item_id + "/")) <= serial
	)

func farming() -> RefCounted:
	return load("res://Scripts/Farming/FarmingSystem.gd").new(state, region.plot_positions, crop)

func delivery() -> Resource:
	return region.delivery
