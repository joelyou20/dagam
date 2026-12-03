extends RefCounted
const DEPENDENCIES := [
	"stats",
]

var _stats: HexBattleStatService

func _init(
	stats_service: HexBattleStatService,
) -> void:
	_stats = stats_service

func _modify(_card: Dictionary, result: Dictionary) -> void:
	result.attack = maxi(0, int(result.attack))

func install() -> bool:
	var service := _stats

	_stats = null

	return service.register_modifier("attack-clamp", 20, _modify)
