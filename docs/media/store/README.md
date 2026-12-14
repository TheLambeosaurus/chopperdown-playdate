# Chopper Down store artwork

![Chopper Down featuring the Viper](website/feature.png)

| Destination | Files | Dimensions in pixels |
|---|---|---|
| Playdate Catalog | [catalog](catalog) | Billboard 380 × 180, wide 380 × 90, small 185 × 90, header 400 × 208 |
| Playdate website | [website](website) | Feature 1600 × 960, wide 1600 × 480, small 800 × 480, transparent wordmark 1200 × 400 |
| Playdate gameplay | [screens](screens) | Five 400 × 240 screenshots and a [looping demo](screens/demo.gif) |
| itch.io | [itch](itch) | Cover 630 × 500, banner 960 × 288, five 800 × 480 screenshots and a [looping demo](itch/demo.gif) |

The cover artwork combines the launcher lettering, the Viper sprite and scenery from the game. Run `bash tools/store_art.sh docs/media/store` with ImageMagick to regenerate the static covers and headers. The layout and export script were AI-assisted.

The screenshots and GIFs came from a scripted Playdate Simulator run with assisted play, selected encounters and a full band. Each GIF shows four excerpts captured at 15 frames per second. Use the hardware timings in the release notes when assessing game performance.
