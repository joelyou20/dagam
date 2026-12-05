# Hex maintenance

The native GDScript battle engine is the only battle implementation. Standard
matches use the current card Resource library and tactical AI. The overworld is
native 2D; the battle board renders its own 3D viewport.

The former RPG battle, party, equipment, carried-item inventory, old menus,
compatibility adapters and training table have been removed. The compact Collection,
Quests and Settings sheets remain. Their common widgets live in `Scripts/UI`.
All carried ownership belongs to the Alchemy card collection, including free test-shop
stock. Player progression stores identity, level and experience only.

`BattleEncounterResource` configures an encounter. `BattleManager` coordinates
freezing/restoring exploration and transactional rewards. No enemy adapter or
training interface is involved. Full game saves own the current encounter and
match; explicit battle pause saves the whole game.

See [card effects](card-effects.md), [native battle verification](native-battle-migration.md)
and [content authoring](content-authoring.md). Follow `AGENTS.md` before changes.
