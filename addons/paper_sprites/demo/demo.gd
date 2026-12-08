extends Node3D
## Paper Sprites demo: cards made in code next to PaperCard nodes placed in the scene.
## Run: godot --path <project> res://addons/paper_sprites/demo/demo.tscn
##      add `-- --screenshot=<file.png>` to save a frame and quit.

const PaperPalette = preload("res://addons/paper_sprites/paper_palette.gd")
const PaperSprites = preload("res://addons/paper_sprites/paper_sprites.gd")

const SLIME := ["......kkkk......", "....kkhhhhkk....", "...khhllhhhhk...", "..khhlwhhhhhhk..",
	"..khhhhhhhhhhk..", ".khhhhhhhkwhkwk.", ".khhhhhhhkkhkkk.", ".khhhhhhhhhhhhk.",
	".kghhhhhhhhrrhk.", ".kgghhhhhhhhhgk.", "..kggggggggggk..", "...kkkkkkkkkk..."]
const ELITE := {"h": "o", "l": "y", "g": "r", "G": "R"}


func _ready() -> void:
	$Camera.look_at_from_position(Vector3(2.6, 8.4, 7.0), Vector3(0, 0.4, 0.5))
	$Sun.look_at_from_position(Vector3(-3, 6, 4), Vector3.ZERO)
	# A row of slimes: plain, palette-swapped elite, ice coat, and rare / epic rarity rings.
	var row := [
		PaperSprites.card(SLIME),
		PaperSprites.card(PaperPalette.swap(SLIME, ELITE)),
		PaperSprites.card(PaperPalette.coat(SLIME, ["i", "c", "C"])),
		PaperSprites.card(SLIME, ["#aebfcc"]),
		PaperSprites.card(SLIME, ["#dcc896", "#dcc896:d"]),
	]
	for n in row.size():
		var holder := Node3D.new()
		holder.position = Vector3((n - 2) * 1.4, 0, 1.2)
		holder.rotation.y = 0.38  # face the camera's yaw, like every card in Paper TD
		holder.add_child(row[n])
		add_child(holder)
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--screenshot="):
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.substr(13))
			print("saved ", a.substr(13))
			get_tree().quit()
