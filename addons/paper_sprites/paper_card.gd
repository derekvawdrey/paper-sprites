@tool
extends MeshInstance3D
## A paper card you can place and edit in the scene tree. Paste rows into `grid`
## ('.' = transparent, letters = palette), or name a grid from `grids_json`.
## Swaps, coat and rings are applied in that order, drawn with `palette`, and the editor
## previews them live.

const PaperPalette = preload("paper_palette.gd")
const PaperSprites = preload("paper_sprites.gd")

## Rows of the sprite. Used when `grid_name` is empty.
@export var grid: PackedStringArray = PackedStringArray([".kkk.", "kyyyk", "kyoyk", "kyyyk", ".kkk."]):
	set(v):
		grid = v
		_rebuild()
## Optional: a JSON file of grids (see PaperSprites.load_grids) and the grid to use from it.
@export_file("*.json") var grids_json := "":
	set(v):
		grids_json = v
		_rebuild()
@export var grid_name := "":
	set(v):
		grid_name = v
		_rebuild()
## Letter -> letter map (level, biome or elite swap), e.g. {"S": "m", "s": "v"}.
@export var swap := {}:
	set(v):
		swap = v
		_rebuild()
## This card's own palette (a PaperPalette .tres). Empty = PaperPalette.active().
## Edits to the palette resource show up live.
@export var palette: PaperPalette:
	set(v):
		palette = v
		_rebuild()
## Optional 3-letter light/mid/dark ramp, e.g. ["i", "c", "C"] for an ice coat.
@export var coat: PackedStringArray = PackedStringArray():
	set(v):
		coat = v
		_rebuild()
## Rings outside the cut edge: "#hex" or a letter, ":d" for dotted (e.g. "#dcc896").
@export var rings: PackedStringArray = PackedStringArray():
	set(v):
		rings = v
		_rebuild()
@export var lit := true:
	set(v):
		lit = v
		_rebuild()
## Centred on its middle instead of standing on its bottom row.
@export var centered := false:
	set(v):
		centered = v
		_rebuild()
## Turn to the current camera's yaw every frame (all cards stay parallel, like pop-up book pages).
@export var face_camera := true
## Show the back (mirrored) instead of the front: a paper flip.
@export var flipped := false

static var _json_cache := {}
var _watched: PaperPalette = null


func _ready() -> void:
	_rebuild()


func _rows() -> Array:
	if grid_name != "" and grids_json != "":
		if not _json_cache.has(grids_json):
			_json_cache[grids_json] = PaperSprites.load_grids(grids_json)
		var g: Dictionary = _json_cache[grids_json]
		if g.has(grid_name):
			return g[grid_name]
	return PaperSprites.norm(Array(grid)) if grid.size() > 0 else ["k"]


func _rebuild() -> void:
	if not is_inside_tree():
		return
	var pal := PaperPalette.active(palette)
	if pal != _watched:
		if _watched != null and _watched.changed.is_connected(_rebuild):
			_watched.changed.disconnect(_rebuild)
		_watched = pal
		pal.changed.connect(_rebuild)
	var g := PaperPalette.swap(_rows(), swap)
	if coat.size() >= 3:
		g = PaperPalette.coat(g, Array(coat), pal)
	PaperSprites.set_card(self, g, Array(rings), centered, lit, pal)


func _process(_delta: float) -> void:
	if not face_camera:
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return
	var f := cam.global_transform.basis.z
	var yaw := atan2(f.x, f.z) + (PI if flipped else 0.0)
	global_rotation = Vector3(0, yaw, 0)
