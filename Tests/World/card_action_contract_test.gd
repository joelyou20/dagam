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
	context.evoke = func(id, point, scene):
		return {
			"ok": id == "owned-rock" and point == Vector2(16, 16) and scene == "independent-zone"
		}
	var action := actions.resolve(context)

	check(action is PlateWeightCardAction, "A pressure plate resolves from explicit target data")
	check(
		action.execute(context).ok, "The action works without an Inscription manager or player node"
	)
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
	var original_plate: CardResource = load("res://Resources/Cards/pressure-plate.tres")

	check(
		original_plate.card_actions[0] is ReturnToOriginCardAction, "Plate owns its return action"
	)
	var carrot: CardResource = load("res://Resources/Cards/carrot.tres")
	var original_food_action := carrot.card_actions[0]

	context.card = carrot.duplicate()
	context.max_stamina = 100
	context.food_daily_cap = 30
	context.stamina = context.max_stamina
	context.food_restored = 0
	context.eat = func(): return {"ok": true}
	check(original_food_action is EatCardAction, "Carrot owns its eating action")
	check(actions.resolve(context) == null, "Eating is unavailable when stamina is full")
	context.stamina = 1

	var climb: CardAction = load("res://Resources/CardActions/climb.tres")
	var stack: CardAction = load("res://Resources/CardActions/stack.tres")
	var dig: CardAction = load("res://Resources/CardActions/dig.tres")
	var alternate_food_action := EatCardAction.new()

	context.card.card_actions = [climb, stack, dig, original_food_action, alternate_food_action]
	check(
		actions.resolve(context) == original_food_action,
		"Unavailable stubs are skipped and the first eligible action wins"
	)
	context.card.card_actions = [alternate_food_action, original_food_action]
	check(actions.resolve(context) == alternate_food_action, "Card list order sets precedence")
	context.card.card_actions = []
	check(actions.resolve(context) == null, "A food stat alone does not supply an action")
	check(carrot.card_actions == [original_food_action], "The authored food list stays unchanged")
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
