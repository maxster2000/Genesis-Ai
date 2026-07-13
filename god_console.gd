extends Control

@onready var text_edit = $TextEdit
@onready var progress_bar = $"../ProgressBar"
@onready var status_label = $StatusLabel  # Добавьте Label с именем StatusLabel

var http_request: HTTPRequest
var http_download: HTTPRequest
var server_url = "http://127.0.0.1:9876"
var spawn_parent: Node3D
var server_pid: int = -1
var server_ready: bool = false

func _ready():
	http_request = HTTPRequest.new()
	http_download = HTTPRequest.new()
	add_child(http_request)
	add_child(http_download)
	
	http_request.request_completed.connect(_on_generate_complete)
	http_download.request_completed.connect(_on_download_complete)
	
	var root = get_tree().root.get_child(0)
	spawn_parent = root.find_child("SpawnedObjects", true, false)
	if not spawn_parent:
		spawn_parent = Node3D.new()
		spawn_parent.name = "SpawnedObjects"
		root.add_child(spawn_parent)
	
	if progress_bar:
		progress_bar.visible = false
	
	text_edit.visible = false
	text_edit.placeholder_text = "Опишите объект... (Enter — создать, Esc — закрыть)"
	
	# Запускаем сервер
	_start_server()

func _start_server():
	if status_label:
		status_label.text = "Запуск AI-сервера..."
		status_label.visible = true
	
	var python_path = ProjectSettings.globalize_path("res://python/python.exe")
	var script_path = ProjectSettings.globalize_path("res://ai_server.py")
	
	# Проверяем существование файлов
	if not FileAccess.file_exists(python_path):
		print("Python не найден по пути: ", python_path)
		if status_label:
			status_label.text = "Ошибка: Python не найден"
		return
	
	if not FileAccess.file_exists(script_path):
		print("ai_server.py не найден по пути: ", script_path)
		if status_label:
			status_label.text = "Ошибка: ai_server.py не найден"
		return
	
	print("Python найден: ", python_path)
	print("Скрипт найден: ", script_path)
	
	# Запускаем через cmd
	var args = ["/c", "start", "Genesis AI Server", python_path, script_path]
	server_pid = OS.create_process("cmd", args)
	
	if server_pid == -1:
		print("Не удалось запустить сервер")
		if status_label:
			status_label.text = "Ошибка запуска"
		return
	
	print("Сервер запущен, PID: ", server_pid)
	
	# Ждём готовности
	await get_tree().create_timer(2.0).timeout
	_check_server()

func _check_server():
	if status_label:
		status_label.text = "Загрузка AI-модели..."
	
	# Пробуем подключиться каждые 3 секунды
	while not server_ready:
		http_request.request(server_url + "/status")
		await get_tree().create_timer(3.0).timeout

func _on_generate_complete(_result, response_code, _headers, body):
	if response_code == 200:
		var data = JSON.parse_string(body.get_string_from_utf8())
		
		# Ответ на /status
		if data.has("ready"):
			if data["ready"]:
				server_ready = true
				if status_label:
					status_label.text = "AI готов"
					await get_tree().create_timer(2.0).timeout
					status_label.visible = false
				print("✅ AI-сервер готов!")
				return
		
		# Ответ на /generate
		if data.has("download_url"):
			if progress_bar:
				progress_bar.value = 70
			var url = server_url + "/download/" + data["download_url"].split("/")[-1]
			http_download.request(url)
	else:
		if not server_ready:
			print("Ждём сервер...")

func _input(event):
	# TAB — показать поле ввода (только когда сервер готов)
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		if server_ready and not text_edit.visible:
			_show_input()
			get_viewport().set_input_as_handled()
	
	# Esc — скрыть поле ввода
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if text_edit.visible:
			_hide_input()
			get_viewport().set_input_as_handled()
	
	# Enter — отправить
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		if text_edit.visible and text_edit.has_focus():
			var prompt = text_edit.text.strip_edges()
			if not prompt.is_empty():
				_send_prompt(prompt)
				text_edit.clear()
			get_viewport().set_input_as_handled()

func _show_input():
	text_edit.visible = true
	text_edit.editable = true
	text_edit.grab_focus()

func _hide_input():
	text_edit.visible = false
	text_edit.editable = false
	text_edit.text = ""
	text_edit.release_focus()

func _send_prompt(prompt: String):
	print("Отправка: ", prompt)
	_hide_input()
	
	if progress_bar:
		progress_bar.visible = true
		progress_bar.value = 10
	
	var body = JSON.stringify({"prompt": prompt, "id": randi()})
	var headers = ["Content-Type: application/json"]
	http_request.request(server_url + "/generate", headers, HTTPClient.METHOD_POST, body)

func _on_download_complete(_result, response_code, _headers, body):
	if response_code != 200:
		_reset_ui()
		return
	
	var dir = "user://generated"
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_absolute(dir)
	
	var filename = "img_" + str(Time.get_unix_time_from_system()) + ".png"
	var filepath = dir + "/" + filename
	
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	file.store_buffer(body)
	file.close()
	
	var image = Image.load_from_file(filepath)
	var texture = ImageTexture.create_from_image(image)
	
	var mesh_instance = MeshInstance3D.new()
	var plane_mesh = PlaneMesh.new()
	
	var img_size = texture.get_size()
	var aspect = img_size.x / img_size.y
	var scale_factor = 3.0
	plane_mesh.size = Vector2(aspect * scale_factor, scale_factor)
	mesh_instance.mesh = plane_mesh
	
	var material = StandardMaterial3D.new()
	material.albedo_texture = texture
	material.flags_transparent = true
	material.flags_unshaded = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mesh_instance.material_override = material
	
	mesh_instance.rotation_degrees = Vector3(-90, 0, 0)
	
	var camera = get_viewport().get_camera_3d()
	if camera:
		mesh_instance.global_position = camera.global_position - camera.global_basis.z * 5
	else:
		mesh_instance.global_position = Vector3(0, 2, 0)
	
	var static_body = StaticBody3D.new()
	var collision = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3(aspect * scale_factor, scale_factor, 0.2)
	collision.shape = box
	static_body.add_child(collision)
	mesh_instance.add_child(static_body)
	
	spawn_parent.add_child(mesh_instance)
	print("✅ Плоскость создана")
	
	if progress_bar:
		progress_bar.value = 100
	
	await get_tree().create_timer(0.5).timeout
	_reset_ui()

func _reset_ui():
	if progress_bar:
		progress_bar.visible = false
		progress_bar.value = 0

func _exit_tree():
	# Закрываем сервер при выходе из игры
	if server_pid != -1:
		OS.kill(server_pid)
