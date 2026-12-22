# Adding a theme

Christmas joy ships with the game and has a source preset in `theme_drafts/christmas_joy.json` and source artwork in `theme_drafts/christmas_joy/`. The preview uses the snowy background, ice frame, snow paths, and the two motifs for isolated tiles and endpoints. Christmas joy shares Vines audio. Christmas Joy uses scripts/winter_village.gd for live board art. The legacy Vines formations stay disabled. Each fresh red 2×2 reserves one space per distinct entrance cell, then pairs adjacent roofs and centers unpaired houses. Only side-adjacent formation origins trigger Tier 3 lights. Green structures use temporary tiles.

1. In a disposable development checkout, run `python3 tools/scaffold_theme.py winter_garden --name "Winter Garden" --preview`.
2. Store source artwork and its assembly JSON in `theme_drafts/<id>/`. Use the same relative paths they should have in `assets/themes/<id>/`. The scaffold copies these files over the Vines template and adds them to the generated manifest. In the preset, `profile_overrides` replaces whole profile sections such as the frame or junction bindings. Use `omit_placeholders` to drop template files once their references have been replaced.
3. Generate a fresh preview in a disposable checkout after changing the source artwork. Open the Themes menu and select the draft. Try both board sizes, exercise the construction tiers, and save an image to the Gallery.
4. Run `tests/test_export_sprite_inventory.gd` and the isolated resource-pack checks in [Android startup checks](android-export-checks.md).

The registry controls availability. For a paid theme, add a unique `play_product` to the theme profile and configure the matching non-consumable one-time product in Play Console. The update bundles the manifest-listed artwork, and the purchase unlocks replay. See [Christmas joy paid theme](christmas-joy-test.md).

## Christmas Joy village placement

The initial 2×2 reserves each distinct entrance cell and fills the rest. The
planner preserves existing buildings, entrances, yards and porches during growth.
Only red cells in a completed red 2×2 belong to the village. Single protrusions
and narrow links between villages remain paths until they complete a square.
Expansion targets the closest
legal count to two houses per yard across the entire village, including reserved
entrances. Within equally close layouts, ordinary cells favor houses 2:1 and
absorbed paths favor yards 2:1. One addition to an already balanced village
uses those probabilities directly.
A density correction of 0.4 times the difference between the target and current
house fraction adjusts both probabilities. External entrances take priority.

The planner compares layouts for all new cells together. It forbids new solid
house squares and runs longer than three, with a four-house exception for bridges.
It prefers the same limits for yards, allowing extra yard space when necessary.
A merge favors a building in each strip between old villages, allowing a full
bridge or staggered half bridges. Up to eleven optional cells use exhaustive
enumeration. Larger fills sample 48 layouts to bound planning time.

Each new house has 16 design, rotation and mirror choices. Matching straight or
overhang edges earn three points per pair, and an eligible porch earns three
points once per house. Fence scores are +2 for a free edge, −1 for an overhang
and −3 for a straight roof. Ties are random. Orientation planning retains up to
256 distinct combinations of edges facing unplanned neighbors. A porch faces
the largest reachable adjacent courtyard by tile count, with two extra points
for external access. The saved artwork records the chosen transforms and porch
directions. The growth clock reveals the planned tiles sequentially.
