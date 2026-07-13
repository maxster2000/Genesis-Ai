extends Control

var spawn_manager = null
var saved_items = []

func _ready():
	var root = get_tree().root.get_child(0)
	spawn_manager = root.find_child("SpawnedObjects", true, false)

func add_item(item_name: String, filepath: String):
	saved_items.append({"name": item_name, "path": filepath})
	
	var button = Button.new()
	button.text = item_name
	button.custom_minimum_size = Vector2(150, 40)
	button.pressed.connect(func(): _on_item_clicked(filepath))
	add_child(button)

func _on_item_clicked(filepath: String):
	if spawn_manager and spawn_manager.has_method("spawn_from_file"):
		spawn_manager.spawn_from_file(filepath)
