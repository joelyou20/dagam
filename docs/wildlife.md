# Wildlife Resources

`Resources/Wildlife/library.tres` explicitly lists the active species. Add a
`WildlifeDefinition` Resource there to introduce another species. No factory switch
or manager constant is required.

Each definition references its CardResource, source cards and actor PackedScene.
It also supplies the spawn event, chance, search radius and whether the source cell
can be used. Current chances remain 2% for Lily Sprite, 35% for Butterfly and 40%
for Worm. Pickup remains a distinct event; studying an object does not remove it
or emit pickup.

A nullable movement Resource keeps stationary creatures still. Wandering and
avoidance are reusable policies under `Scripts/Wildlife/Movement`. Their Inspector
fields control home radius, walking/escape speed, threat distance and pauses. The
same policy can be shared, or made unique for a species. Policies receive a
`WildlifeMovementContext` with coordinates, seeded RNG and a scene-scoped valid-step
query. They do not access the player, Alchemy singleton or species names.

Animation uses standard `SpriteFrames`. Butterfly has two authored wing frames;
other species can supply different frames without another script. Animation data
is shared and read-only. Each runtime actor owns its clock, destination and RNG.

`WildlifeSpawner` owns spawn decisions over explicitly supplied records, saved
rolls, RNG, day, scene identity and a placement query. Failed chance/placement
attempts remain recorded for the day. Another scene cannot consume a roll. Placement
checks the configured creature footprint across all occupied cells. The application
factory constructs these dependencies; the Alchemy transaction persists or rolls
back the operation. Movement updates go through the ledger's command method.

Retained scene queries use a record provider so a restored or rolled-back snapshot
cannot leave wildlife reading an old dictionary. Grid geometry is shared in
`WorldGridMath`; application-level grid queries remain in `WorldGrid`.

`Tests/World/WildlifeResources.tscn` checks configurable species, alternate source
cards, chance validation, duplicate definitions, footprints, scene isolation,
repeat/failed rolls, movement constraints and query freshness. `ItemWorld.tscn`
checks spawned actors, fleeing, interaction holds and persistence in the playable map.
