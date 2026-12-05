# World sprite authoring

Add a `WorldSpriteResource` to `Resources/WorldSprites/registry.tres`. Give it a
unique sprite key, an actor scene, grid dimensions, and one or more trigger object
keys. An inscription card is a separate property for alchemy. The spawner uses
the sprite key and dimensions to record the spawn and find space on the grid.

Choose a spawn condition in the Inspector. `OnZoneVisit` supplies the daily
rolls for Butterfly and Lily Sprite. `OnSourceAction` matches an explicit action
such as pickup. Studying an object leaves it in the world and does not emit
pickup. `OnPlayerApproach` matches proximity events supplied with an observer
position. A failed roll or blocked placement still uses the attempt for that
source and day.

Assign a movement Resource from `Scripts/AI/WorldSprite`. `RandomPatrolAI` has
separate settings for radius, speed and pause duration. `FleeOnApproachAI` adds
alert distance, escape speed and an optional vision cone. Butterfly patrols,
Lily Sprite flees, and Worm stays in place. `WorldSpriteController` owns each
actor's facing, destination, timers and random state.

`WorldController` opens the configured starting zone when using the world
wrapper. A direct zone can use `WorldZoneController` with a placed
`Scenes/Player.tscn`. The zone supplies its terrain and schedules sprite
spawns. `PlayerController` owns input, movement, camera setup and positioning
at spawn markers. `WorldPlacement` checks whether a sprite can occupy named
grid cells in that zone.
