# Christmas joy paid theme

Christmas joy ships in the game update. An unowned copy offers one game per local installation. The player can leave and resume it. Once the game ends, the finished board is saved and the next-piece area opens the Google Play purchase option. An acknowledged purchase moves the theme into the owned section and enables the replay button.

Create and activate a non-consumable one-time product with the ID `christmas_joy` in Play Console for `org.shinegame.tiles`. Set its price and availability there. Tiles displays the formatted price for the offer it passes to checkout. The earlier `christmas_joy_test` product and desktop preview receipt were for the checkout prototype.

To check the purchase end to end, upload an Android App Bundle with an unused version code to a Play test track, set up a license tester, and install through Play. Finish the trial, cancel checkout, then complete it. Restart once, then remove and reinstall the app to verify that Play restores ownership. Trial progress is stored on-device and survives updates. A reinstall without backup can start a new local trial.

For another paid theme, add its artwork manifest and registry profile with a unique `play_product` value. The menu, trial saves, price handling, and replay unlock use that registry entry.

## Code redemption

The existing finished-trial condition now shows Redeem code below the purchase
button. The shared menu dialog contains eight character boxes, accepts paste,
automatically advances focus, and supports backward deletion. Only `xmas2627`
(case-insensitive) unlocks Christmas. Other `XMAS`+four-digit codes are rejected.
Redemption is saved separately in `user://theme_redemptions.json`, so Google Play
purchase refreshes cannot revoke it. An unlocked paid theme leads the owned menu
section; the completed trial board is preserved and replay becomes available.
The code is a local promotional unlock, not server-validated purchase evidence.
Fresh installations start Easy, 9×9, Vines; existing sessions retain their settings.

Run `tests/test_christmas_artwork.gd`, `tests/test_christmas_redemption.gd`, and
`tests/test_paid_themes.gd` to check junction ports, code persistence and purchase
compatibility. The original 1254×1254 snow texture is stored in
`assets/themes/christmas_joy/sprites/tier0/christmas_joy_tier0_ground_color0_01.png`.
The shared occupied-background layer draws it beneath occupied squares only,
including in saved images; empty squares retain the theme floor.
