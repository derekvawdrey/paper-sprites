@tool
extends RefCounted
## The letter palette and the two recolour operations. Static API, no autoload needed:
##   const PaperPalette = preload("res://addons/paper_sprites/paper_palette.gd")
##   PaperPalette.swap(grid, {"S": "m", "s": "v"})      # fixed letter map (level / biome / elite)
##   PaperPalette.coat(grid, ["i", "c", "C"])           # every colour onto a light/mid/dark ramp
##   PaperPalette.set_palette({"k": "#000000", ...})    # use your own letters

## Default 32-letter palette (see SPRITE_SPEC.md in the Paper TD project).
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
## Letters coat() never recolours (ink outline and white highlights).
static var keep := ["k", "w"]

static var HEX := {}
static var PAL := {}
static var _swap_cache := {}


## Replace the palette: {letter: "#rrggbb"}. Clears cached swaps.
static func set_palette(hex: Dictionary) -> void:
	HEX = hex.duplicate()
	PAL.clear()
	for k in HEX:
		PAL[k] = Color(HEX[k])
	_swap_cache.clear()


static func _ensure() -> void:
	if PAL.is_empty():
		set_palette(DEFAULT_HEX)


## A palette letter or a "#rrggbb" string to a Color.
static func color(ch: String) -> Color:
	_ensure()
	if PAL.has(ch):
		return PAL[ch]
	return Color(ch)


static func has_letter(ch: String) -> bool:
	_ensure()
	return PAL.has(ch)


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
## ramp[1] if > .35, else ramp[2].
static func coat(grid: Array, ramp: Array) -> Array:
	_ensure()
	var map := {}
	for row in grid:
		for ch in row:
			if ch == "." or ch in keep or map.has(ch):
				continue
			var L := lum(PAL[ch]) if PAL.has(ch) else 0.53
			map[ch] = ramp[0] if L > 0.62 else (ramp[1] if L > 0.35 else ramp[2])
	return swap(grid, map)
