extends SceneTree
## Target decisions remain testable without a controller, engine or scene-tree actor.
const Decisions = preload("res://Scripts/Hex/HexBattleTargeting.gd")
var commands: Array = []
var checks := 0


class TargetView:
	extends RefCounted
	signal option_selected(index: int)
	signal cancelled
	var shown: Dictionary = {}

	func show_selection(selection: Dictionary) -> void:
		shown = selection.duplicate(true)

	func update_overlay(_selection: Dictionary) -> void:
		pass

	func clear() -> void:
		shown = {}


class Picker:
	extends RefCounted
	signal selected(index: int)

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		quit(1)

func run() -> void:
	var view := TargetView.new()
	var picker := Picker.new()
	var decisions := Decisions.new(view, func(_title, _options): return picker)
	var hand := {"id": "spell", "uid": "hand", "owner": 0}
	var unit := {"id": "unit", "uid": "target", "owner": 1}
	var snapshot := {
		"active": 0,
		"choice": null,
		"players":
		[
			{"hand": [hand], "board": [], "artifacts": [], "discard": []},
			{"hand": [], "board": [unit], "artifacts": [], "discard": []}
		]
	}

	decisions.command_requested.connect(func(command): commands.append(command))
	decisions.synchronize(snapshot, {"spell": {"id": "spell"}})
	snapshot.players[1].board.clear()
	var options := [{"index": 3, "label": "Target", "target": "target"}]

	check(decisions._begin_targeting("Aim", options, "play", "hand"), "Snapshot finds legal target")
	check(view.shown.destinations[0].side == 1, "Target uses the supplied immutable snapshot")
	decisions._pick_target({}, {"zone": "board", "side": 0, "slot": 5})
	check(commands.is_empty(), "An invalid visual target emits no command")
	view.option_selected.emit(0)
	check(
		commands == [{"op": "play", "index": 3, "uid": "hand"}],
		"Selection emits only command intent"
	)
	decisions._clear_targeting()
	check(view.shown.is_empty(), "Cancellation clears presentation cues")
	commands.clear()
	decisions.show_options(
		"Search", [{"index": 9, "label": "Book", "task": {"kind": "draw"}}], "choice"
	)
	decisions.synchronize(snapshot, {})
	picker.selected.emit(9)
	check(commands.is_empty(), "A picker from a replaced interaction cannot issue a stale command")
	decisions.dispose()
	check(not view.option_selected.has_connections(), "Disposal disconnects renderer callbacks")
	print("Isolated targeting contract checks passed: ", checks)
	quit()
