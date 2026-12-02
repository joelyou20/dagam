class_name QuestRewardFlag
extends QuestReward

@export var flag_name: FlagData.FlagName

var flag_manager := FlagManager

func valid_reward() -> bool:
	return FlagData.FlagName.values().has(flag_name) and flag_name != FlagData.FlagName.UNSET

func apply_reward() -> bool:
	return AlchemyManager.transact(func(): return grant(AlchemyManager), false).ok

func grant(_manager: Node) -> Dictionary:
	if not valid_reward():
		return {"ok": false, "message": "Invalid reward definition."}

	flag_manager.set_flag(flag_name)

	return {"ok": true}
