@tool
extends EditorPlugin
## Registers the PaperCard node ("Add Child Node"), the PaperPalette resource ("New Resource")
## and the project-wide default palette setting (Project Settings > Paper Sprites > Palette).

const PaperPalette = preload("paper_palette.gd")


func _enter_tree() -> void:
	add_custom_type("PaperCard", "MeshInstance3D", preload("paper_card.gd"), null)
	add_custom_type("PaperPalette", "Resource", PaperPalette, null)
	if not ProjectSettings.has_setting(PaperPalette.SETTING):
		ProjectSettings.set_setting(PaperPalette.SETTING, "")
	ProjectSettings.set_initial_value(PaperPalette.SETTING, "")
	ProjectSettings.add_property_info({"name": PaperPalette.SETTING, "type": TYPE_STRING,
		"hint": PROPERTY_HINT_FILE, "hint_string": "*.tres,*.res"})
	ProjectSettings.set_as_basic(PaperPalette.SETTING, true)


func _exit_tree() -> void:
	remove_custom_type("PaperCard")
	remove_custom_type("PaperPalette")
