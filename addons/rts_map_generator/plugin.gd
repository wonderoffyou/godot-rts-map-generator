@tool
extends EditorPlugin

func _enter_tree() -> void:
	add_tool_menu_item("Open RTS Map Generator Demo", _open_demo)

func _exit_tree() -> void:
	remove_tool_menu_item("Open RTS Map Generator Demo")

func _open_demo() -> void:
	if ResourceLoader.exists("res://demo/demo.tscn"):
		get_editor_interface().open_scene_from_path("res://demo/demo.tscn")
	else:
		push_warning("Install the optional demo folder first.")
