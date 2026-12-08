@tool
extends EditorPlugin
## Registers the PaperCard node so it shows up in "Add Child Node".


func _enter_tree() -> void:
	add_custom_type("PaperCard", "MeshInstance3D", preload("paper_card.gd"), null)


func _exit_tree() -> void:
	remove_custom_type("PaperCard")
