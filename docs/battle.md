# Battle in DaGam

Battle runs inside the root Godot project. Open `project.godot` and run the configured
`Scenes/TerrainTest.tscn`. Use the compact Collection screen to build a deck and
meet the rival for a Standard battle. See [the prototype guide](inscription.md) for
world interactions and collection controls.

## Rules and content

The current roster contains 79 item cards. Earlier sets, their artwork and card
frame templates remain archived. Cards play freely without Power or terrain
requirements. Decks contain 20 cards, with a two-copy limit. Incomplete collection decks are filled from the starter definition. The enemy uses the tactical
AI. There are no live Blitz, tournament or Legend modes.

Battles begin with a seeded coin flip and five-card opening hand. Mulliganing
immediately starts the selected first player's turn. Creature losses and Exposure
are separate defeat conditions; see [Exposure](battle-exposure.md). Both players' turns
share a displayed round number. A match draws after 60 complete rounds.

## Code ownership

- `BattleSessionManager` owns the application session and battle-screen lifetime.
- `BattleSession` accepts structured commands and returns detached views. It validates
  a complete candidate before loading it; rejected loads preserve the live match.
- `Scripts/Battle/Rules/BattleTable.gd` composes native GDScript domain services.
  Queries, legality, stats, drawing, damage, lifecycle, turns, effects and AI each
  have their own responsibility. Domain code has no scene-tree or autoload dependency.
- Card Resources select explicit mechanic handlers with ordered task/event registries. There
  is no evaluation of JavaScript or parsing of printed card text into mechanics.
- `BattleView` provides the UI contract, including legal actions, pending choices,
  statuses and visual events. Presentation does not decide outcomes.
- Immutable card/item/sprite definitions come from the shared typed content catalog.
  See [content authoring](content-authoring.md). The starter has one authored JSON
  definition; the current rival deck is a typed Resource in `Resources/Battle/Rules`.
- `BattleAI` evaluates isolated simulations using public information. Its randomness
  is seeded independently, so planning neither mutates the match nor peeks at draws.

The project needs Godot 4.6.3; it no longer requires QuickJS, a C extension, Node,
MSYS2, or platform-specific battle binaries. Python remains an authoring and CI tool.
Full-size `.cardtex` card images and their frame generators remain available.

## Battle presentation

The battle screen fills the window. Its isolated, supersampled 3D viewport renders
battle portraits, shadows, subtle idle movement and placement/combat effects. Native
screen-space UI renders readable stats, the hand, piles and previews. Deck and
discard piles sit beside the field with number-only labels.

Click or drag a hand card to a highlighted destination. Pending effects animate
their source and legal targets, with an aiming arrow. Deck/discard searches use a
translucent backdrop and clickable cards. Hold a highlighted board card to activate
its ability; Recycle is available through the discard pile. Hover previews show
keyword descriptions and current statuses beside the card. Gear appears as small
sprite badges on its unit. Animation completion never changes battle rules.

## Verification

Install authoring tools with `python -m pip install -r requirements-dev.txt`, then:

```sh
python tools/check_code_style.py
python tools/ci/run_godot.py -- --editor --import --quit
python tools/ci/run_godot.py -- --script res://Tests/Battle/Native/session_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Battle/Native/card_traces_test.gd
python tools/ci/run_godot.py --timeout 300 -- --script res://Tests/Battle/Native/self_play_test.gd
python tools/ci/run_godot.py --render -- --script res://Tests/Battle/town_ui_test.gd
```

The workflow also checks opening animations, board placement, direct targeting,
card searches, shared saves, world encounters, quests and Farmer recruitment.
See [migration verification](native-battle-migration.md) for baseline provenance
and the replacement of obsolete archived-card tests.
