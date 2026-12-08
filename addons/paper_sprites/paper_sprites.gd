@tool
extends RefCounted
## Letter grid -> Image -> texture -> paper card mesh. Static API, no autoload needed:
##   const PaperSprites = preload("res://addons/paper_sprites/paper_sprites.gd")
##   var card := PaperSprites.card([".kk.", "kyyk", ".kk."])      # MeshInstance3D standing card
##   var epic := PaperSprites.card(grid, ["#dcc896"])              # + a rarity ring
##   var img := PaperSprites.make_image(grid, ["#aebfcc:d"])       # dotted ring, for PNG export
##   var night := PaperSprites.card(grid, [], false, true, true, load("res://night.tres"))  # own palette
##
## Grid format: an Array of equal-length Strings. '.' is transparent, every other character is
## a PaperPalette letter. The engine adds a 1 px cut edge (`edge`, white by default) by
## 8-neighbour dilation, then one ring per entry in `rings` ("#hex" or a letter; ":d" = dotted).
## Every function that draws takes an optional palette (a PaperPalette resource); without one it
## uses PaperPalette.active(): `current`, the project setting, or the built-in palette.

const PaperPalette = preload("paper_palette.gd")

## Pixels per world unit. 16 = a 16 px sprite is 1 unit tall.
static var px := 16.0
## Cut edge colour (letter or "#hex").
static var edge := "w"
## Self-light on lit cards, so the side facing away from the sun isn't black.
static var default_emit := 0.12

static var _info := {}
static var _mats := {}
static var _shaders := {}


static func norm(g: Array) -> Array:
	var w := 0
	for r in g:
		w = maxi(w, r.length())
	var out: Array = []
	for r in g:
		out.append(r.rpad(w, "."))
	return out


## Build a grid from fn(i, j) -> letter or "" and outline it with `ink`
## (any empty cell 4-touching a filled one becomes ink; ink "." = no outline).
static func grid_of(w: int, h: int, fn: Callable, ink := "k") -> Array:
	var g: Array = []
	for j in h:
		var r := ""
		for i in w:
			var ch = fn.call(i, j)
			r += ch if ch is String and ch != "" else "."
		g.append(r)
	if ink == ".":
		return g
	var out: Array = []
	for j in h:
		var r := ""
		for i in w:
			var ch: String = g[j][i]
			if ch == ".":
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var x: int = i + o.x
					var y: int = j + o.y
					if x >= 0 and y >= 0 and x < w and y < h and g[y][x] != ".":
						ch = ink
						break
			r += ch
		out.append(r)
	return out


## Pad a hand-drawn grid by 1 and ink-outline it.
static func rows_g(rows: Array, ink := "k") -> Array:
	var g := norm(rows)
	return grid_of(g[0].length() + 2, g.size() + 2, func(i: int, j: int):
		var y: int = j - 1
		var x: int = i - 1
		if y < 0 or y >= g.size() or x < 0 or x >= g[0].length():
			return ""
		var ch: String = g[y][x]
		return "" if ch == "." else ch, ink)


## Load grids from JSON. Accepts {"G": {name: rows}} (with an optional "PAL" {letter: "#hex"}
## that becomes PaperPalette.current if `apply_palette`), a plain {name: rows}, or one sprite
## {"name": ..., "grid": rows}.
static func load_grids(path: String, apply_palette := false) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		push_error("PaperSprites: cannot read %s as a JSON object" % path)
		return {}
	if apply_palette and d.has("PAL"):
		PaperPalette.set_palette(d["PAL"])
	var src: Dictionary = d["G"] if d.has("G") else ({d["name"]: d["grid"]} if d.has("grid") else d)
	var out := {}
	for k in src:
		if src[k] is Array and not src[k].is_empty():
			out[k] = norm(src[k])
	return out


## Grid + rings -> Image, padded by (1 + rings) transparent px on every side.
static func make_image(g: Array, rings: Array = [], pal: PaperPalette = null) -> Image:
	pal = PaperPalette.active(pal)
	var P := 1 + rings.size()
	var h := g.size()
	var w: int = g[0].length()
	var W2 := w + 2 * P
	var H2 := h + 2 * P
	var m := PackedStringArray()
	m.resize(W2 * H2)
	for y in h:
		var row: String = g[y]
		for x in row.length():
			if row[x] != ".":
				m[(y + P) * W2 + x + P] = row[x]
	var specs: Array = [edge] + rings
	for spec in specs:
		var parts: PackedStringArray = spec.split(":")
		var c := parts[0]
		var dotted := parts.size() > 1
		var add := PackedInt32Array()
		for j in H2:
			for i in W2:
				if m[j * W2 + i] != "":
					continue
				var hit := false
				for b in range(-1, 2):
					var y := j + b
					if y < 0 or y >= H2:
						continue
					for a in range(-1, 2):
						var x := i + a
						if x >= 0 and x < W2 and m[y * W2 + x] != "":
							hit = true
							break
					if hit:
						break
				if hit and (not dotted or (i + j) % 2 == 0):
					add.append(j * W2 + i)
		for idx in add:
			m[idx] = c
	var img := Image.create_empty(W2, H2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for idx in m.size():
		if m[idx] != "":
			img.set_pixel(idx % W2, idx / W2, PaperPalette.color(m[idx], pal))
	return img


## Texture from an image, with transparent pixels given their neighbour's colour (alpha 0)
## so linear sampling at a silhouette doesn't fade to a dark fringe.
static func tex(img: Image) -> ImageTexture:
	var out := img.duplicate()
	out.fix_alpha_edges()
	return ImageTexture.create_from_image(out)


## Drop every cached image, texture and material (cards already built keep theirs).
## Edited palettes get fresh cache entries, so call this after many live palette edits.
static func clear_cache() -> void:
	_info.clear()
	_mats.clear()


## Cached card data: {img, tex, w, h (world units), pad (px), grid, rings}.
static func info(g: Array, rings: Array = [], pal: PaperPalette = null) -> Dictionary:
	pal = PaperPalette.active(pal)
	var key := "/".join(PackedStringArray(g)) + "|" + ",".join(PackedStringArray(rings)) + "|" + edge + \
		"|%d.%d" % [pal.get_instance_id(), pal.version]
	if _info.has(key):
		return _info[key]
	var img := make_image(g, rings, pal)
	var d := {
		"key": key, "img": img, "tex": tex(img),
		"w": img.get_width() / px, "h": img.get_height() / px, "pad": 1 + rings.size(),
		"grid": g, "rings": rings,
	}
	_info[key] = d
	return d


## The card as a flat silhouette (hit flash).
static func flash_tex(d: Dictionary, col := Color("#fffbe8")) -> ImageTexture:
	var k := "flash" + col.to_html()
	if not d.has(k):
		var img: Image = d["img"].duplicate()
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.5:
					img.set_pixel(x, y, col)
		d[k] = tex(img)
	return d[k]


## Left (0) or right (1) half of a card, e.g. for tearing it in two.
static func half_tex(d: Dictionary, side: int) -> ImageTexture:
	var k := "half%d" % side
	if not d.has(k):
		var img: Image = d["img"]
		var hw := img.get_width() / 2
		d[k] = tex(img.get_region(Rect2i(side * hw, 0, hw, img.get_height())))
	return d[k]


## Sharp-bilinear pixel shader: every texel draws the same size with a 1 screen-pixel
## anti-aliased border, so cards stay crisp at any scale and angle (plain nearest filtering at
## a non-integer scale gives uneven texels that shimmer).
const SHADER_BODY := """
uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform float emit = 0.0;
vec2 sharp(vec2 uv) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 p = uv * size;
	vec2 box = clamp(fwidth(p), vec2(1e-5), vec2(1.0));
	vec2 tx = p - 0.5 * box;
	vec2 off = smoothstep(vec2(1.0) - box, vec2(1.0), fract(tx));
	return (floor(tx) + 0.5 + off) / size;
}
void fragment() {
	vec4 c = texture(tex, sharp(UV));
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	EMIT_LINE
}
"""


## Lit cards: light the side that faces the camera as the front. A card mirrored with a
## negative scale (a shooter turning to aim) flips its winding, so without this its visible side
## counts as the back face and gets its normal turned away from the camera, and the sun.
const LIT_LINES := """EMISSION = c.rgb * emit;
	if (dot(NORMAL, VIEW) < 0.0) { NORMAL = -NORMAL; }"""


static func shader(lit: bool, on_top := false, receive := false) -> Shader:
	var key := "%s%s%s" % [lit, on_top, receive]
	if not _shaders.has(key):
		var modes := ["cull_disabled", "depth_draw_opaque"]
		modes += ["diffuse_lambert", "specular_disabled"] if lit else ["unshaded"]
		if not receive:
			modes.append("shadows_disabled")
		if on_top:
			modes.append("depth_test_disabled")
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode %s;\n" % ", ".join(modes) + \
			SHADER_BODY.replace("EMIT_LINE", LIT_LINES if lit else "")
		_shaders[key] = sh
	return _shaders[key]


## Card material (cached per texture and options).
##   lit: Lambert + `emit` self-light; false = flat colour (projectiles, UI-ish effects).
##   on_top: ignore depth (damage numbers). receive: take shadows (off for upright cards:
##   a card shadowing itself gives striped acne; on for things lying on the ground).
static func material(t: Texture2D, lit := true, on_top := false, receive := false, emit := -1.0) -> ShaderMaterial:
	if emit < 0.0:
		emit = default_emit
	var key := "%d|%s|%s|%s|%s" % [t.get_instance_id(), lit, on_top, receive, emit]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = shader(lit, on_top, receive)
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("emit", emit)
	if on_top:
		m.render_priority = 5
	_mats[key] = m
	return m


static func quad(d: Dictionary, centered: bool, half := -1) -> QuadMesh:
	var k := "quad%s%d" % [centered, half]
	if not d.has(k):
		var q := QuadMesh.new()
		var w: float = d["w"] if half < 0 else d["w"] / 2.0
		q.size = Vector2(w, d["h"])
		if not centered:
			q.center_offset = Vector3(0, d["h"] / 2.0 - d["pad"] / px, 0)
		d[k] = q
	return d[k]


## A paper card. Not centred = the origin sits on the sprite's bottom row (the cut edge hangs
## below), so it stands on the ground. The card faces +Z; turn its parent to face the camera.
static func card(g: Array, rings: Array = [], centered := false, lit := true, shadow := true, pal: PaperPalette = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	set_card(mi, g, rings, centered, lit, pal)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Re-skin an existing card (new grid, coat, rings or palette) in place.
static func set_card(mi: MeshInstance3D, g: Array, rings: Array = [], centered := false, lit := true, pal: PaperPalette = null) -> void:
	var d := info(g, rings, pal)
	mi.mesh = quad(d, centered)
	mi.material_override = material(d["tex"], lit)
	mi.set_meta("info", d)


## Half card (side 0 = left, 1 = right), origin on the bottom row like card().
static func half_card(d: Dictionary, side: int, lit := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = quad(d, false, side)
	mi.material_override = material(half_tex(d, side), lit)
	return mi
