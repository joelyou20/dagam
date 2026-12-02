# Reusable item and card definitions

`Resources/Alchemy/catalog.json` remains the single authoring source shared with the
battle engine and card-image generator. Do not hand-edit a second list of card rules
in `.tres` files. Add/change the JSON definitions and export their Godot resources:

```sh
godot --headless --path . --script res://tools/content/import_catalog.gd
```

The deterministic export is `Resources/Content/catalog.tres`. Open it in Godot's
Inspector to browse its typed card, world-item and sprite subresources. These are
actual reusable Resources, not runtime card instances. `ContentCatalog` installs
validated definitions behind a catalog API; its compatibility dictionaries and
returned definitions are independent snapshots. Atlas images remain shared, while
animated actors receive their own mutable atlas-region Resources.

`Scenes/World/AlchemyItem.tscn` composes an interaction sensor, visual and collider.
The actor delegates geometry and appearance to these reusable scene components.
`InteractionCharge.tscn` owns the progress ring and feedback presentation. Wildlife
subclasses use the same components when instantiated by their species definitions.

World placements contain instance IDs and positions; they do not change definitions.
Battle HP, ownership, stacks and study status remain runtime state. Card artwork is
loaded by `Scripts/Content/CardAssets.gd`, independent of the hand/collection Button.

After changing content, run the importer, commit its output and run:

```sh
godot --headless --path . --script res://Tests/Content/catalog_test.gd
```
