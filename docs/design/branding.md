# Lazer Chaser branding

## App icon

Use the vector Ozzie head. The rounded terracotta tile ties the icon to the room. A scalloped cream silhouette, folded-ear marks, dark eyes and nose, and a tan muzzle carry Ozzie’s likeness. The rimmed red dot identifies what he is chasing. The silhouette and facial marks carry the icon at small sizes. The curl details and eye highlights become visible in larger exports.

The portrait and vector were compared at native pixel sizes after scaling the portrait from its 256 px source. A tighter photo crop would enlarge the face but lose some of the outer curls and ear silhouette.

| Size | Portrait | Vector |
| --- | --- | --- |
| 16 × 16 | Reads as a mottled circle. Eye and nose details merge with coat and shadow. | The cream head and dark facial marks read as a dog. The dot reads as a bright red accent. |
| 32 × 32 | Reads as a light dog’s head. Eye and nose placement is soft and the background competes with the coat. | Both eyes, the nose and the rimmed dot are distinct. |
| 48 × 48 | The muzzle and curls start to read, but the pale coat still blends with the tile in places. | The curl silhouette and warm muzzle are clear. |
| 256 × 256 | Shows the strongest likeness, including the coat texture and muzzle tint. The photo also includes floor and cast shadow. | The folds and curls read clearly, and the face and laser remain distinct across shell backgrounds. |

The source is [icon.svg](../../assets/art/branding/icon.svg). Seven square PNGs cover 16, 32, 48, 64, 128, 256 and 512 px. The multiframe `icon.ico` is unused and kept with the branding assets. At full opacity, the face markings contrast **16.05:1** against the fur and **8.46:1** against the muzzle.

The icon and wordmark use the GDD §6 dot palette. The dark edge `#310B19` contrasts **16.57:1** against the cream rim `#FFF7EB` and **4.37:1** against the terracotta tile `#AC7056`. The rim contrasts **3.37:1** against the red band `#FF344F`, and the hot core `#FFD8DF` contrasts **2.76:1** against the red band. The icon uses a broad red band and a compact hot core so the dot stays red at shell sizes.

## Title

Use the single-line **Lazer Chaser** lockup on the start panel. The forward-slanted lettering and rising trail lead to the rimmed laser dot. The light letter face sits inside a dark keyline with a terracotta offset, so the counters and letter edges hold up on the room floor. The logo SVG uses outlined Atkinson Hyperlegible Bold letterforms and needs no installed font.

Use [logo_1920.png](../../assets/art/branding/logo_1920.png) at **440 × 75 logical px** on the start panel, with aspect ratio preserved. For a compact placement, keep at least **256 logical px** of width. Leave at least **12 logical px** of clear space around the image. Use the exact accessible title **Lazer Chaser**. If the title is rendered as text, use **Atkinson Hyperlegible Bold, 42 logical px** in `#FFF7EB` on the dark panel.

| Title edge or face | Background | Contrast |
| --- | --- | ---: |
| Cream face `#FFF7EB` | HUD or panel `#28222A` | 14.61:1 |
| Cream face `#FFF7EB` | Terracotta tile `#AC7056` | 3.79:1 |
| Dark keyline `#33251F` | Terracotta tile `#AC7056` | 3.65:1 |
| Cream face `#FFF7EB` | Its dark keyline `#33251F` | 13.86:1 |

Ratios throughout use sRGB relative luminance, rounded to two decimals, for solid colors at full opacity. The tile combination is for the large outlined title. Use the dark panel for small text.

## Type and layout

Use **Atkinson Hyperlegible Regular (400)** and **Bold (700)**. The open counters, distinct numeral shapes and tabular numeral feature suit the timer at small sizes. Both unmodified TTFs and the [SIL Open Font License 1.1](../../assets/fonts/OFL.txt) are bundled. The license permits distribution in a commercial game. Include its copyright and license text with the fonts in the distributed game. [Upstream font and license](https://github.com/google/fonts/tree/main/ofl/atkinsonhyperlegible)

Sizes below are in the GDD’s 960 × 540 logical frame. Double them at the target 1920 × 1080 display size. Vertically center the HUD text in the 48 px strip, with 16 logical px of side padding. Keep the score anchored left, the state anchored to the center, and the countdown right-aligned in a field of at least 72 logical px. Set tabular numerals for the timer and use the whole-second countdown defined in the GDD.

| HUD content | Weight / logical size | Text on `#28222A` | Contrast |
| --- | --- | --- | ---: |
| Almosts 0/3 | Bold 22 px | `#FFF7EB` | 14.61:1 |
| Whole-second countdown | Bold 32 px | `#FFF7EB` | 14.61:1 |
| Pounce! | Bold 24 px | `#FFF7EB` | 14.61:1 |
| Recovering | Bold 24 px | `#E1CBD0` | 10.10:1 |
| Next sweep / Get close, then pounce | Regular 18 px | `#E1CBD0` | 10.10:1 |

Keep the HUD state in the same center slot so changes in word length and mixed input cues leave the score and timer stationary. Show “Next sweep” during the diamond preview, “Recovering” during the miss cooldown, and “Pounce!” when a pounce can score. Otherwise, when the dot is live, show “Get close, then pounce” with the active input glyph. Use the GDD’s range-ring changes. Show the recovery fill below “Recovering” along the bottom of the center slot, 3 logical px high in `#D9AF93` on the strip (7.77:1).

Use Bold 24 px `#FFF7EB` for the room labels. Show “Almost!” above the dot’s catch position and “Miss!” above Ozzie’s position at the missed press.

| Start, pause and result panels | Weight / logical size | Text on `#28222A` | Contrast |
| --- | --- | --- | ---: |
| Pause, Three almosts!, The dot got away | Bold 38 px | `#FFF7EB` | 14.61:1 |
| Run summary, including score and time left | Bold 24 px | `#FFF7EB` | 14.61:1 |
| Instructions and control labels | Regular 20 px, Bold 18 px inside binding chips | `#E1CBD0` | 10.10:1 |
| Start / Resume / Retry | Bold 22 px | Per button state below | 6.47:1 or higher |

Use solid `#28222A` panels, 24 logical px of internal padding, and at least 12 logical px between control rows and button groups. Show Steer, Pounce and Brake on the start panel. Pair device glyphs with words, including Space and Shift for keyboard or mouse, and A/south and X/west for gamepad. For arrow keys use drawn arrow marks or labeled keycaps because the bundled font lacks the four arrow glyphs. Update hints from the GDD’s active-input rules.

## Button states

Give actionable buttons a minimum height of 44 logical px, horizontal padding of at least 16 px and a corner radius of 10 px. Keep the label and hit area steady through all states.

The default fill `#8E002B` is a darkened UI accent added to the GDD palette for buttons. It gives the cream label `#FFF7EB` a contrast ratio of **9.04:1**.

| State | Fill | Label | Contrast | Visual behavior |
| --- | --- | --- | ---: | --- |
| Default | `#8E002B` | `#FFF7EB` | 9.04:1 | Use a 1 px `#E1CBD0` border to define the button against the panel. |
| Hover | `#FFF7EB` | `#28222A` | 14.61:1 | Keep the light fill while the pointer is over the enabled button. |
| Keyboard or gamepad focus | Current button fill | Current button label | At least 9.04:1 | Draw a 2 px `#FFF7EB` outer ring with a 2 px panel-colored gap. The ring contrasts 14.61:1 against the gap. Keep the ring visible during hover and press. |
| Pressed | `#310B19` | `#FFF7EB` | 16.57:1 | Keep the border, with a 2 px light inset along the bottom edge for added feedback. |
| Disabled | `#625477` | `#FFF7EB` | 6.47:1 | Use a dashed `#E1CBD0` border, skip in focus navigation and block activation. |

When a panel opens, focus its primary enabled button. Route mouse click, keyboard Space and gamepad A/south to the panel action per the GDD. Consume the press and release through the transition into play. Use the text label, ring, and in-game indicators so readiness, misses, and points read with audio muted.

## Development integration

In Project Settings, set Application → Config → Icon to the 512 × 512 `icon_512.png` and Application → Boot Splash → Image to the 1920 × 326 `logo_1920.png`. Set the boot splash BG Color and the web page background to `#28222A` to match the HUD and letterbox. Set GUI → Theme → Custom Font to the Regular TTF. The equivalent project settings are below. [Godot ProjectSettings reference](https://docs.godotengine.org/en/latest/classes/class_projectsettings.html)

```ini
[application]
config/icon="res://assets/art/branding/icon_512.png"
boot_splash/image="res://assets/art/branding/logo_1920.png"
boot_splash/bg_color=Color(0.156863, 0.133333, 0.164706, 1)

[gui]
theme/custom_font="res://assets/fonts/AtkinsonHyperlegible-Regular.ttf"
```

Export the WebGL build as `index.html`. With HTML → Export Icon enabled, Godot uses the project icon to generate the favicon (`index.icon.png`) and `index.apple-touch-icon.png`. It exports the boot splash image as `index.png`. [Godot Web export guide](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_web.html) · [Godot Web exporter](https://github.com/godotengine/godot/blob/master/platform/web/export/export_plugin.cpp)

Keep the Regular default for instructions and apply the Bold font as a theme override for scores, button labels, headings and feedback. For the timer, use a `FontVariation` with Bold as its base font and `opentype_features = {"tnum": 1}`. Use the PNG wordmark as a transparent texture with proportional scaling. [Godot FontVariation reference](https://docs.godotengine.org/en/latest/classes/class_fontvariation.html#class-fontvariation-property-opentype-features)

## QA acceptance

- At 16 px, identify a light dog silhouette on a dark-edged tile. At 16 and 32 px, the dot should read as bright red. At 32 and 48 px, the eyes, nose and dot should remain distinct. Check the favicon in a browser tab and confirm that `index.apple-touch-icon.png` shows the branded icon. During loading, check that the splash wordmark stays proportional and that the page and splash backgrounds match the letterbox.
- Read **Lazer Chaser** at the 440 px start-panel placement and at 256 px against both palette backgrounds. Confirm the transparent PNG has clean edges, the trailing dot is clear, and the image stays proportional.
- Check the 960 × 540 and 1920 × 1080 fitted views and resize with letterboxing. Let the timer cross a digit boundary. Confirm stable alignment, uncropped labels and distinct numbers. Verify the readiness, miss, almost and preview states with audio muted.
- Use keyboard, mouse and gamepad for start, pause, resume, win, timeout and retry. The primary action should be findable through the visible focus or hover states, clearly acknowledge presses, and remain inactive when disabled. Verify the start panel teaches Brake and that confirmation does not carry into steering or pouncing. Observe whether a fresh player can locate Retry without prompting.
