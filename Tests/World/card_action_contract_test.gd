extends Node
const ActionManager = preload("res://Scripts/Managers/CardActionManager.gd")
const Stamina = preload("res://Scripts/Player/PlayerStamina.gd")
var checks := 0
var spent := 0

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func run() -> void:
	var actions := ActionManager.new()
	var context := CardActionContext.new()

	context.card = load("res://Resources/Cards/rock.tres")
	context.scene = "independent-zone"
	context.point = Vector2(16, 16)
	context.can_place = func(_point, _size): return true
	context.sources = [
		{
			"item": "pressure-plate",
			"state": "physical",
			"position": [32, 16],
			"size_in_cells": Vector2i(2, 1)
		}
	]
	context.owned_copies = [{"id": "owned-rock"}]
	context.materialize = func(id, point, scene):
		return {
			"ok": id == "owned-rock" and point == Vector2(16, 16) and scene == "independent-zone"
		}
	var action := actions.resolve(context)

	check(
		action != null and action.action_id == "plate_weight",
		"A pressure plate resolves from explicit target data"
	)
	check(action.execute(context).ok, "The action works without an Alchemy manager or player node")
	context.point = Vector2(48, 16)
	check(actions.resolve(context) == action, "The second cell of the plate accepts a Rock")
	context.point = Vector2(80, 16)
	check(actions.resolve(context) == null, "The cell beyond the plate rejects placement")
	context.sources.clear()
	check(actions.resolve(context) == null, "A Rock has no unrestricted placement action")
	context.card = load("res://Resources/Cards/mattock.tres")
	check(actions.resolve(context) == null, "Mattock has no retired tilling action")
	context.card = load("res://Resources/Cards/carrot-seeds.tres")
	check(actions.resolve(context) == null, "Seeds have no retired planting action")
	var food_action = load("res://Scripts/Cards/CardActions/EatAction.gd").new()

	var carrot: CardResource = load("res://Resources/Cards/carrot.tres")

	context.card = carrot
	context.max_stamina = 100
	context.food_daily_cap = 30
	context.stamina = context.max_stamina
	context.food_restored = 0
	check(
		food_action.applies_to_card(context.card),
		"Applicability identifies the card independently of current stamina"
	)
	check(
		not food_action.can_execute(context),
		"Execution eligibility rejects food when stamina is full"
	)
	context.stamina = 1
	check(
		food_action.can_execute(context),
		"The same applicable card becomes executable when recovery is possible"
	)
	check(
		context.stamina == 1 and context.food_restored == 0,
		"Predicate checks never consume cards or mutate recovery state"
	)
	var state := PlayerResource.new()

	state.stamina = 5
	state.food_restored = 25
	var stamina := Stamina.new(state)
	var result: Dictionary = stamina.eat(
		carrot,
		func():
			spent += 1

			return true
	)

	check(result.ok and result.restored == 5, "Food honors the remaining daily allowance")
	check(
		spent == 1 and state.stamina == 10 and state.food_restored == 30,
		"Recovery consumes one card"
	)
	check(not stamina.eat(carrot, func(): return true).ok, "Food cannot bypass the daily cap")
	state.food_restored = 0
	var before := state.duplicate(true)

	check(not stamina.eat(carrot, func(): return false).ok, "Missing owned cards reject recovery")
	check(
		state.stamina == before.stamina and state.food_restored == before.food_restored,
		"A rejected consume does not change stamina"
	)
	print("Isolated world-card action checks passed: ", checks)
	get_tree().quit()
