# FerryDock and connected areas

The default game entry is `Scenes/Environments/FerryDock.tscn`. It uses the existing World/Player
composition and starts on the dock. `Scenes/TerrainTest.tscn` remains the meadow
prototype fixture; its NPC quests, shop and battle tests are unchanged.

## Connected locations

| Scene under `Scenes/Environments` | Layout and connections |
| --- | --- |
| `FerryDock.tscn` | Coastal landing, jetty, boats and beach objects; forest exit inland; Ferry Captain and Mayor greetings |
| `ForestPath.tscn` | Winding woodland route, creek ford, crossroads and a flower glade reached by a concealed path around fallen logs; connections to dock and garden |
| `HomeExterior.tscn` | Cottage, overgrown garden, pond and open lawn for later furnishing; forest route and front door |
| `PlayerHome.tscn` | Hearth, dining area, reading desk, sleeping nook, portrait and cabinet note; front door and cellar stairs |
| `HomeBasement.tscn` | Stone/timber storage cellar, workbench, shelves and inscribable objects; return stairs |

Walk across the outdoor map exits to travel. Face doors or stairs and use the
existing interaction action to enter them. Return markers are inside the area and
outside automatic exit sensors. Water, scenery and building collision stay in the
saved scenes. Trees have narrow trunk collision instead of blocking their canopy.

The cottage note hints at a key beneath the garden hedge. Inspect the key to keep
it; its flag unlocks the cellar. This is optional: the normal bed rest interaction
works before entering the cellar. Face the bed and press E to open the sleep dialogue. Hold Q to inscribe a source and receive a
card without removing its source.

## Design reference and scope

This environment pass follows sections 10, 11 and 14 of the supplied
**Game Design Document v0.5**, especially the dock-to-cottage first-day route,
ordinary welcoming atmosphere, visible discoveries, optional cellar investigation
and the portrait/cabinet-note environmental clues. It also follows recent project
decisions: native2D overworld, cards as collectibles, source-preserving Inscription,
32px grid and authored Godot scenes. The accepted painted ground/cliff TileSet supplies the maps.

The cellar contains an Axe card pickup and inscribable Axe and Ladder props.
Interacting with the violet crystal releases the Mythicat in a one-time encounter.
The companion remains visible by the crystal on later visits.
Facing one of the fallen logs by the flower glade with an equipped Axe card lets
the player clear the direct route. A successful use spends the card and removes
the log from the saved zone. The concealed trail also reaches the glade. Rest
advances the existing day system. The Mayor and Ferry Captain have four-direction idle
and walk animations. Finish the Mayor’s welcome to open the forest exit and start the escort. He follows
through the forest and cottage grounds until the player enters the cottage.
On entering Forest Path, the Mayor introduces Inscription, supplies five Blank
Cards and asks the player to inscribe three different kinds of items. The quest
tracks distinct types in the journal without gating the route to the cottage.
Forest Path uses the saved escort-started flag as its prerequisite. After the
transition, the zone root activates and consumes the entry flag when it offers
the lesson. Accepted lessons stay complete or in progress across visits. A
dismissed lesson can be offered again on a return visit or after loading a save.
The escort start and finish flags are part of the existing save data.

## Edit in Godot

Open any location in the 2D editor. Its **Ground** TileMapLayer owns the terrain
cells; **Cliffs** layers own cliff pieces. **Objects** contains saved reusable
card-source scenes with stable local source IDs. The item source node lists any
items that renew daily. Shopkeepers can offer an authored `QuestResource` from `Resources/Quests`.
The zone's exported **Terrain** reference identifies Ground for world bounds and
walkability. Do not assign decorative tile layers to the optional **Solids** field:
that field treats every occupied cell as blocked.

Saved markers identify return positions and points of interest. Saved door nodes
own their destination scene and marker. The cottage exterior uses the existing Simple House card sprite through the
reusable `Scenes/Environments/Scenery/Cottage.tscn` visual/collision scene. The rooms have
editable static collision shapes for their walls. Scenery uses existing card-linked object sprites; the earlier decorative atlases
and procedural terrain collections are removed. No runtime builder, layout JSON
or scene generator owns these environments; edit and save the `.tscn` files.

Dock greetings and inspection text use `DialogResource` files under
`Resources/Dialog`. `DialogueInteraction.tscn` calls `DialogManager` and emits
`inspected` so other components can react.
Speakers can assign a shared portrait set and choose an expression per line. Lines
without a matching expression use the speaker's default portrait.
The garden key connects that signal to `FlagOutput.activate`; `FlagVisibility`
reads the same `cottage/cellar-key` flag to hide the discovered key.
A second visibility binding reveals the cellar transition when the key flag is set.
Full-game saves already persist flags, collection and scene/position state.

## Verification

```sh
python tools/ci/run_godot.py -- res://Tests/World/FerryDock.tscn
```

The focused test covers scene/resource contracts, player-sized collision and swept
route reachability, transition links, safe return markers, actual movement,
locked/unlocked cellar access, key persistence, source-preserving Inscription,
rest and full-save reload. It runs in CI. The original meadow remains separately
tested by the existing overworld, editor-authoring and NPC quest tests.
