# World actor spawning and movement

`Resources/Wildlife/library.tres` lists the card actors that can spawn from world
objects. Each entry references its CardResource, source cards, actor scene, and
animation. Shared `Spawner` logic resolves chance and grid placement. The
`CardSourceSpawner` adapter records the result within the Alchemy transaction.

Choose a spawn condition Resource in the Inspector. `OnLevelVisit` supplies the
daily rolls for Butterfly and Lily Sprite. `OnSourceAction` matches an explicit
action such as pickup. Studying an object leaves it in the world, so it does not
emit pickup. `OnPlayerApproach` is available for callers that supply a proximity
event and the observer position. A failed roll or blocked placement still uses
the attempt for that source and day.

Assign a movement Resource from `Scripts/AI/WorldSprite`. `RandomPatrolAI` has
separate settings for radius, speed and pause duration. `FleeOnApproachAI` adds
an alert distance, escape speed and optional facing cone. Butterfly uses patrol,
Lily Sprite uses flee, and Worm stays in place. Enable the cone in the Inspector
to allow an approach from behind. The actor owns its facing, destination, timers
and RNG and receives legal destinations through `LevelGridOccupancy`.

For a playable level, place `Scenes/Player.tscn` on a walkable tile and assign the
level’s terrain. The Player scene owns its Movement node. The level binds the
terrain check and sets the camera limits. Scene transitions use the destination
marker and carry the existing player across.
