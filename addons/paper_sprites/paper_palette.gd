@tool
extends Resource
## A letter palette: which colour each grid letter draws as. It is a Resource, so you can save
## one as a .tres and edit its colours in the inspector, or build one in code.
##
## Which palette a sprite uses, most specific first:
##   1. one passed to the card:  PaperSprites.card(grid, [], false, true, true, my_palette)
##      (or the `palette` field of a PaperCard node)
##   2. PaperPalette.current, which you can set at runtime:  PaperPalette.current = load("res://night.tres")
##   3. the project setting paper_sprites/palette (a .tres path)
##   4. the built-in 32-letter palette (DEFAULT_HEX, also saved as default_palette.tres)
##
##   const PaperPalette = preload("res://addons/paper_sprites/paper_palette.gd")
##   PaperPalette.swap(grid, {"S": "m", "s": "v"})      # fixed letter map (level / biome / elite)
##   PaperPalette.coat(grid, ["i", "c", "C"])           # every colour onto a light/mid/dark ramp

const Self = preload("paper_palette.gd")
const SETTING := "paper_sprites/palette"

## The built-in 32-letter palette (SPRITE_SPEC.md in the Paper TD project).
const DEFAULT_HEX := {
	"k": "#2b2230", "w": "#fbf7ef",
	"G": "#2f5d3a", "g": "#3f7d45", "h": "#5ea04f", "l": "#8cc461",
	"B": "#4a3426", "b": "#6e4c34", "n": "#946a45", "t": "#bf9466",
	"S": "#4c4f5c", "s": "#6b6f7d", "a": "#8e93a0", "e": "#b9bdc6",
	"P": "#3d2a5c", "p": "#5c3f86", "q": "#8463b3",
	"R": "#8c2f2f", "r": "#c4483c", "o": "#e8735a", "y": "#f2c14e",
	"C": "#2f7f9e", "c": "#4fb7cf", "i": "#a6ecf2",
	"m": "#5d6b85", "v": "#7f8faa", "x": "#a9b7cf",
	"j": "#ece5d3", "z": "#cbbf9f", "u": "#b88a2c", "f": "#ecc95c",
}

## Letter -> colour.
@export var colors: Dictionary[String, Color] = {}:
	set(v):
		colors = v
		_edited()
## Letters coat() leaves alone (the ink outline and white highlights).
@export var keep: PackedStringArray = PackedStringArray(["k", "w"]):
	set(v):
		keep = v
		_edited()

## Bumped on every edit; sprite caches include it, so an edited palette rebuilds its cards.
var version := 0

## The palette sprites use when none is passed. Null = the project setting, else the default.
static var current: Self = null
static var _fallback: Self = null
static var _swap_cache := {}
static var _warned := {}


func _edited() -> void:
	version += 1
	emit_changed()


## Change one letter's colour. Use this (or assign a whole new `colors`) rather than editing
## the dictionary in place, so cards built from this palette know to rebuild.
func set_color(letter: String, c: Color) -> void:
	colors[letter] = c
	_edited()


## A palette from {letter: "#rrggbb" or Color}.
static func from_hex(hex: Dictionary) -> Self:
	var p := Self.new()
	var c: Dictionary[String, Color] = {}
	for k in hex:
		c[k] = Color(hex[k])
	p.colors = c
	return p


## The palette to use: `pal` if given, else `current`, else the project setting, else the default.
static func active(pal: Self = null) -> Self:
	if pal != null:
		return pal
	if current != null:
		return current
	if _fallback == null:
		var path: String = ProjectSettings.get_setting(SETTING, "")
		if path != "" and ResourceLoader.exists(path):
			_fallback = load(path)
		if _fallback == null:
			_fallback = from_hex(DEFAULT_HEX)
	return _fallback


## Old API: make {letter: "#hex"} (or a palette) the current palette.
static func set_palette(hex_or_palette) -> void:
	current = hex_or_palette if hex_or_palette is Self else from_hex(hex_or_palette)


## A palette letter or a "#rrggbb" string to a Color. A letter the palette doesn't have falls
## back to the built-in palette, so a palette can list only the letters it changes.
static func color(ch: String, pal: Self = null) -> Color:
	var p := active(pal)
	if p.colors.has(ch):
		return p.colors[ch]
	if DEFAULT_HEX.has(ch):
		return Color(DEFAULT_HEX[ch])
	if ch.begins_with("#"):
		return Color(ch)
	if not _warned.has(ch):
		_warned[ch] = true
		push_warning("PaperPalette: no colour for letter '%s'" % ch)
	return Color.MAGENTA


static func has_letter(ch: String, pal: Self = null) -> bool:
	return active(pal).colors.has(ch)


## Rec. 601 luma, as in the prototype (Color.get_luminance() uses Rec. 709 weights,
## which would move some colours across coat()'s thresholds).
static func lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


## Replace letters by map and leave the rest. Cached. A null or empty map returns the grid.
static func swap(grid: Array, map) -> Array:
	if map == null or map.is_empty():
		return grid
	var key := "/".join(PackedStringArray(grid)) + "|" + str(map)
	if _swap_cache.has(key):
		return _swap_cache[key]
	var out: Array = []
	for row in grid:
		var r := ""
		for ch in row:
			r += map.get(ch, ch)
		out.append(r)
	_swap_cache[key] = out
	return out


## Map each colour (except `keep` letters and '.') onto ramp[0] if luminance > .62,
## ramp[1] if > .35, else ramp[2]. Luminance is read from `pal` (or the active palette).
static func coat(grid: Array, ramp: Array, pal: Self = null) -> Array:
	var p := active(pal)
	var map := {}
	for row in grid:
		for ch in row:
			if ch == "." or ch in p.keep or map.has(ch):
				continue
			var L := lum(color(ch, p)) if ch.length() == 1 else 0.53
			map[ch] = ramp[0] if L > 0.62 else (ramp[1] if L > 0.35 else ramp[2])
	return swap(grid, map)
