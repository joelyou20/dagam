extends RefCounted
## Farm progress and consumable rewards are part of the same Alchemy transaction.
const PLOTS := [
	Vector3(-1.125, 0.02, 1.125),
	Vector3(-1.375, 0.02, 1.125),
	Vector3(-1.125, 0.02, 1.375),
	Vector3(-1.375, 0.02, 1.375)
]
const BED := Vector3(0.375, 0.02, 2.0)
const PLATE := Vector3(-2.125, 0.02, -0.375)
const RENEWABLE := ["rock", "flower", "lily", "carp", "sturgeon", "squirrel"]
const MAX_STAMINA := 100
const TRANSFORM_COST := 10
const HOLD_SECONDS := 0.8
const TAP_SECONDS := 0.2
const FOOD_DAILY_CAP := 30
var state: Dictionary = fresh()

static func fresh() -> Dictionary:
	return {
		"day": 1,
		"serial": 0,
		"seeds": 6,
		"stamina": MAX_STAMINA,
		"food_restored": 0,
		"plots": [{}, {}, {}, {}],
		"request_accepted": false,
		"request_done": false,
		"puzzle_done": false,
		"rival_won": false
	}

func advance() -> Dictionary:
	state.day += 1
	state.stamina = MAX_STAMINA
	state.food_restored = 0

	return {
		"ok": true, "message": "A new day. Your crops have grown and fresh wildlife has arrived."
	}

func prepare(index: int, manager: Node) -> Dictionary:
	if not _plot_index(index) or not state.plots[index].is_empty():
		return failure("This plot is already prepared.")

	if manager.ledger.rock_at(PLOTS[index], WorldGrid.CELL_SIZE * 0.7):
		return failure("Clear the rock from this plot first.")

	state.plots[index] = {"prepared": true}

	return {"ok": true}

func plant(index: int) -> Dictionary:
	if not _plot_index(index) or not state.plots[index].get("prepared", false):
		return failure("Prepare the soil first.")

	if state.seeds <= 0 or state.plots[index].has("planted"):
		return failure("You need a seed and an empty prepared plot.")

	state.seeds -= 1
	state.serial += 1
	state.plots[index] = {
		"prepared": true, "planted": state.day, "crop": "crop/carrot/" + str(int(state.serial))
	}

	return {"ok": true}

func harvest(index: int, as_card: bool, manager: Node) -> Dictionary:
	if not ready(index):
		return failure("These carrots need two days to grow.")

	var id: String = state.plots[index].crop

	state.plots[index] = {"prepared": true}
	state.seeds += 1

	if as_card:
		return manager.ledger.capture(id, "carrot", manager)

	return manager.ledger.take(id, "carrot", manager)

func eat(definition: String, manager: Node) -> Dictionary:
	var recovery: int = manager.items.get(definition, {}).get("stamina_restore", 0)
	var food: Array = manager.ledger.bag(definition)

	if recovery <= 0 or food.is_empty():
		return failure("You do not have this food in physical definition.")

	if state.stamina >= MAX_STAMINA:
		return failure("Your stamina is already full.")

	if state.food_restored >= FOOD_DAILY_CAP:
		return failure("Food cannot restore more stamina today. Sleep to recover.")

	var restored := mini(
		recovery, mini(MAX_STAMINA - state.stamina, FOOD_DAILY_CAP - state.food_restored)
	)

	food[0].state = "spent"
	state.stamina += restored
	state.food_restored += restored

	return {"ok": true, "restored": restored, "message": "Restored %d stamina." % restored}

func deliver(manager: Node) -> Dictionary:
	if not state.request_accepted or state.request_done:
		return failure("There is no delivery waiting.")

	var carrots: Array = manager.ledger.bag("carrot")

	if carrots.size() < 3:
		return failure("Mara needs three physical carrots. Card items do not count.")

	for object in carrots.slice(0, 3):
		object.state = "spent"

	state.request_done = true
	state.seeds += 3

	return {
		"ok": true,
		"message":
		"Mara takes the carrots and gives you three seeds. The kitchen has a farmer again."
	}

func claim_puzzle(manager: Node) -> Dictionary:
	if (
		state.puzzle_done
		or not manager.ledger.item_at("pressure-plate", PLATE)
		or not manager.ledger.rock_at(PLATE)
	):
		return failure("The gate needs a rock on the pressure plate.")

	state.puzzle_done = true
	state.seeds += 2

	return {"ok": true, "message": "Inside the old gardener's chest you find two carrot seeds."}

func finish_duel(won: bool) -> Dictionary:
	if won and not state.rival_won:
		state.rival_won = true
		state.seeds += 2

		return {
			"ok": true,
			"message": "Your first victory! Your rival gives you two seeds for tomorrow's crop."
		}

	return {"ok": true}

func ready(index: int) -> bool:
	return (
		_plot_index(index)
		and state.plots[index].has("planted")
		and state.day >= state.plots[index].planted + 2
	)

func natural_id(entry: Dictionary) -> String:
	return (
		entry.id
		+ ("/day-" + str(int(state.day)) if entry.item in RENEWABLE and state.day > 1 else "")
	)

func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.get("plots") is Array or data.plots.size() != 4:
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
	var crop = plot.get("crop")

	return (
		(planted is int or planted is float)
		and is_finite(float(planted))
		and planted >= 1
		and planted <= day
		and planted == int(planted)
		and crop is String
		and crop.begins_with("crop/carrot/")
		and crop.trim_prefix("crop/carrot/").is_valid_int()
		and int(crop.trim_prefix("crop/carrot/")) <= serial
	)

func _plot_index(index: int) -> bool:
	return index >= 0 and index < PLOTS.size()

func failure(message: String) -> Dictionary:
	return {"ok": false, "message": message}
