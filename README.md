# Paper Sprites (Godot 4 addon)

![Demo: slimes with swaps, coats and rarity rings, and tower walls at three levels](screenshots/demo.png)

Pixel sprites written as letter grids, shown as pop-up paper cards in 3D:

- a 1 px white cut edge around each silhouette, plus optional rarity rings outside it
  (solid `"#dcc896"` or dotted `"#dcc896:d"`)
- palette swaps (`swap`) for levels, biomes and elite enemies, and colour-ramp coats
  (`coat`) for elements and status effects
- a sharp-bilinear card shader: every texel draws the same size with a 1 px anti-aliased border,
  so cards stay crisp at any zoom or angle, and lit cards get a little self-light

Requires Godot 4.2 or newer (tested on 4.7.2) and works with every renderer. It has no
autoloads, no class_name globals and no imported assets, so it runs even in projects that have
never been opened in the editor.

## Install

Copy `addons/paper_sprites/` into your project. Optionally enable **Paper Sprites** under
Project > Project Settings > Plugins to get a `PaperCard` entry in "Add Child Node". The code
API works without the plugin enabled.

Demo: `godot --path <your project> res://addons/paper_sprites/demo/demo.tscn`

## Grid format

```gdscript
const SLIME := ["..kkkk..",
                ".khhllk.",
                "khwkhhhk",
                "kgggggk.",
                ".kkkkk.."]
```

`.` is transparent and every other character is a palette letter. Draw the ink outline (`k`)
yourself, but not the white edge. 16 px = 1 world unit (`PaperSprites.px`). The default palette
is the 32-letter Paper TD palette (`PaperPalette.DEFAULT_HEX`). Use your own with
`PaperPalette.set_palette({"k": "#000000", "w": "#ffffff", ...})`.

## Code API

```gdscript
const PaperSprites = preload("res://addons/paper_sprites/paper_sprites.gd")
const PaperPalette = preload("res://addons/paper_sprites/paper_palette.gd")

var c := PaperSprites.card(SLIME)                         # MeshInstance3D standing on its bottom row
var e := PaperSprites.card(SLIME, ["#dcc896"])            # with an epic ring
var b := PaperSprites.card(SLIME, [], true, false)        # centred, unlit (projectiles, badges)
PaperSprites.set_card(c, PaperPalette.coat(SLIME, ["i", "c", "C"]))   # re-skin in place (ice)

PaperPalette.swap(grid, {"S": "m", "s": "v", "a": "x"})   # stone -> slate
PaperSprites.make_image(grid, rings).save_png("user://slime.png")
var grids := PaperSprites.load_grids("res://sprites.json") # {"G": {name: rows}}, {name: rows} or one {"name","grid"}
```

| Function | Purpose |
|---|---|
| `card(grid, rings=[], centered=false, lit=true, shadow=true)` | New card mesh |
| `set_card(mi, grid, rings, centered, lit)` | Change a card's grid, coat or rings |
| `make_image(grid, rings)` / `tex(image)` | Image with cut edge / texture with colour bleed for clean edges |
| `info(grid, rings)` | Cached `{tex, img, w, h, pad}` (size in world units) |
| `material(tex, lit, on_top, receive, emit)` | The card shader material |
| `flash_tex(info)`, `half_tex(info, side)`, `half_card(info, side)` | Hit flash silhouette, tear-in-half halves |
| `grid_of(w, h, fn, ink)`, `rows_g(rows, ink)` | Procedural grids with an automatic ink outline |
| `PaperPalette.swap / coat / color / set_palette` | Recolouring and palette |

Cards face +Z. To make them pop-up-book billboards, turn each card's parent to the camera yaw
every frame. Unlike `Sprite3D` billboard mode, this keeps all cards parallel and keeps shadows
correct. A paper flip is a 180-degree turn, which shows the mirrored back.

Shadows: upright cards cast shadows but don't receive them, because a card shadowing itself
gives striped acne. Pass `receive = true` to `material()` for things lying on the ground.

## PaperCard node

A `MeshInstance3D` with inspector fields: `grid` (rows), or `grids_json` plus `grid_name`;
`swap` (dictionary); `coat` (3 letters); `rings`; `lit`; `centered`; `face_camera` (turn to the
active camera's yaw); `flipped`. It previews live in the editor.

## Run the demo from a clone

```
godot --path .
```

This repo includes a minimal `project.godot` whose main scene is the demo.

## License

MIT. See [LICENSE](LICENSE).
