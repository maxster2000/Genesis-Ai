extends Node3D

var selected_object: Node3D = null
var editor_mode: bool = false
var current_tool: String = "move"
var spawn_parent: Node3D
var last_mouse_pos: Vector2 = Vector2.ZERO

func _ready():
	var root = get_tree().root.get_child(0)
	spawn_parent = root.find_child("SpawnedObjects", true, false)
	if not spawn_parent:
		spawn_parent = Node3D.new()
		spawn_parent.name = "SpawnedObjects"
		root.add_child(spawn_parent)
	
	print("🎮 Режим игры. F1 — редактор")

func _input(event):
	# F1 — переключить редактор
	if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		editor_mode = not editor_mode
		_deselect_object()
		current_tool = "move"
		if editor_mode:
			print("🔧 РЕДАКТОР ВКЛ | G-двигать S-масштаб R-вращать Esc-снять Delete-удалить D-копия F5-сохранить F9-загрузить")
		else:
			print("🎮 РЕДАКТОР ВЫКЛ")
		get_viewport().set_input_as_handled()
	
	if not editor_mode:
		return
	
	# Выбор инструмента и горячие клавиши
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_G:
				current_tool = "move"
				print("Инструмент: ПЕРЕМЕЩЕНИЕ")
				get_viewport().set_input_as_handled()
			KEY_S:
				current_tool = "scale"
				print("Инструмент: МАСШТАБ")
				get_viewport().set_input_as_handled()
			KEY_R:
				current_tool = "rotate"
				print("Инструмент: ВРАЩЕНИЕ")
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				_deselect_object()
				current_tool = "move"
				get_viewport().set_input_as_handled()
			KEY_DELETE:
				if selected_object:
					selected_object.queue_free()
					selected_object = null
					print("Удалено")
				get_viewport().set_input_as_handled()
			KEY_D:
				if selected_object:
					var dup = selected_object.duplicate()
					dup.global_position += Vector3(2, 0, 0)
					spawn_parent.add_child(dup)
					_select_object(dup)
					print("Копия создана")
				get_viewport().set_input_as_handled()
			KEY_X:
				if selected_object:
					selected_object.rotation_degrees = Vector3(-90, 0, 0)
					print("Сброс поворота")
				get_viewport().set_input_as_handled()
			KEY_F5:
				_save_scene()
				get_viewport().set_input_as_handled()
			KEY_F9:
				_load_scene()
				get_viewport().set_input_as_handled()
	
	# Клик — выбрать объект
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_try_select_object(event.position)
			get_viewport().set_input_as_handled()

func _process(_delta):
	if not editor_mode or not selected_object:
		return
	
	if Input.is_key_pressed(KEY_ALT):
		return
	
	var mouse_delta = _get_mouse_delta()
	if mouse_delta == Vector2.ZERO:
		return
	
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return
	
	match current_tool:
		"move":
			var right = camera.global_basis.x * mouse_delta.x * 0.01
			var up = camera.global_basis.y * -mouse_delta.y * 0.01
			selected_object.global_position += right + up
		
		"rotate":
			selected_object.rotate_y(mouse_delta.x * 0.01)
			selected_object.rotate_x(mouse_delta.y * 0.01)
		
		"scale":
			var s = 1.0 + mouse_delta.x * 0.005
			selected_object.scale *= s

func _get_mouse_delta() -> Vector2:
	var current = get_viewport().get_mouse_position()
	var delta = current - last_mouse_pos
	last_mouse_pos = current
	return delta

func _try_select_object(pos: Vector2):
	var camera = get_viewport().get_camera_3d()
	if not camera:
		return
	
	var from = camera.project_ray_origin(pos)
	var to = from + camera.project_ray_normal(pos) * 1000
	
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	var result = space_state.intersect_ray(query)
	
	if result:
		var obj = result.collider
		while obj and not obj is MeshInstance3D:
			obj = obj.get_parent()
		
		if obj and obj is MeshInstance3D:
			_select_object(obj)
			last_mouse_pos = pos
			return
	
	_deselect_object()

func _select_object(obj: Node3D):
	_deselect_object()
	selected_object = obj
	if obj is MeshInstance3D and obj.material_override:
		obj.material_override.albedo_color = Color(1.3, 1.3, 0.8, 1.0)
	print("Выбрано: ", obj.name if obj else "ничего")

func _deselect_object():
	if selected_object and selected_object is MeshInstance3D:
		if selected_object.material_override:
			selected_object.material_override.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	selected_object = null

func _save_scene():
	var save_data = {
		"objects": []
	}
	
	var dir = "user://scenes"
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_absolute(dir)
	
	for child in spawn_parent.get_children():
		if child is MeshInstance3D:
			var obj_data = {
				"position": [child.global_position.x, child.global_position.y, child.global_position.z],
				"rotation": [child.rotation_degrees.x, child.rotation_degrees.y, child.rotation_degrees.z],
				"scale": [child.scale.x, child.scale.y, child.scale.z],
				"texture_path": ""
			}
			
			if child.material_override and child.material_override.albedo_texture:
				var tex = child.material_override.albedo_texture
				var img = tex.get_image()
				var tex_filename = "obj_" + str(save_data["objects"].size()) + ".png"
				var tex_path = dir + "/" + tex_filename
				img.save_png(tex_path)
				obj_data["texture_path"] = tex_filename
			
			save_data["objects"].append(obj_data)
	
	var timestamp = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var filename = "scene_" + timestamp + ".json"
	var file = FileAccess.open(dir + "/" + filename, FileAccess.WRITE)
	file.store_string(JSON.stringify(save_data, "\t"))
	file.close()
	
	print("✅ Сцена сохранена: ", filename)

func _load_scene():
	var dir = "user://scenes"
	if not DirAccess.dir_exists_absolute(dir):
		print("Нет сохранений")
		return
	
	var files = []
	var all_files = DirAccess.get_files_at(dir)
	for f in all_files:
		if f.ends_with(".json"):
			files.append(f)
	
	if files.is_empty():
		print("Нет сохранений")
		return
	
	files.sort()
	var filename = files[-1]
	var file = FileAccess.open(dir + "/" + filename, FileAccess.READ)
	var json_text = file.get_as_text()
	file.close()
	
	var save_data = JSON.parse_string(json_text)
	
	# Очищаем текущую сцену
	for child in spawn_parent.get_children():
		child.queue_free()
	
	# Загружаем объекты
	for obj_data in save_data["objects"]:
		var mesh_instance = MeshInstance3D.new()
		var plane_mesh = PlaneMesh.new()
		mesh_instance.mesh = plane_mesh
		
		if obj_data["texture_path"] != "":
			var tex_path = dir + "/" + obj_data["texture_path"]
			if FileAccess.file_exists(tex_path):
				var image = Image.load_from_file(tex_path)
				var texture = ImageTexture.create_from_image(image)
				
				var img_size = texture.get_size()
				var aspect = img_size.x / img_size.y
				var scale_factor = 3.0
				plane_mesh.size = Vector2(aspect * scale_factor, scale_factor)
				
				var material = StandardMaterial3D.new()
				material.albedo_texture = texture
				material.flags_transparent = true
				material.flags_unshaded = true
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh_instance.material_override = material
		
		mesh_instance.global_position = Vector3(obj_data["position"][0], obj_data["position"][1], obj_data["position"][2])
		mesh_instance.rotation_degrees = Vector3(obj_data["rotation"][0], obj_data["rotation"][1], obj_data["rotation"][2])
		mesh_instance.scale = Vector3(obj_data["scale"][0], obj_data["scale"][1], obj_data["scale"][2])
		
		var static_body = StaticBody3D.new()
		var collision = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = Vector3(mesh_instance.scale.x, mesh_instance.scale.y, 0.2)
		collision.shape = box
		static_body.add_child(collision)
		mesh_instance.add_child(static_body)
		
		spawn_parent.add_child(mesh_instance)
	
	print("✅ Сцена загружена: ", filename)
