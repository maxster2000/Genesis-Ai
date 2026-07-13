extends Node3D

var http_request: HTTPRequest
var http_download: HTTPRequest
var server_url = "http://127.0.0.1:9876"

func _ready():
	http_request = HTTPRequest.new()
	http_download = HTTPRequest.new()
	add_child(http_request)
	add_child(http_download)
	
	http_request.request_completed.connect(_on_generate_complete)
	http_download.request_completed.connect(_on_download_complete)
	
	var root = get_tree().root.get_child(0)
	var control = root.find_child("Control", true, false)
	if control and control.has_signal("object_requested"):
		control.object_requested.connect(_on_generate_request)

func _on_generate_request(prompt: String):
	print("Генерация: ", prompt)
	var body = JSON.stringify({"prompt": prompt, "id": randi()})
	var headers = ["Content-Type: application/json"]
	http_request.request(server_url + "/generate", headers, HTTPClient.METHOD_POST, body)

func _on_generate_complete(_result, response_code, _headers, body):
	if response_code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if data.has("download_url"):
		http_download.request(server_url + "/download/" + data["download_url"].split("/")[-1])

func _on_download_complete(_result, response_code, _headers, body):
	if response_code != 200:
		return
	
	# Сохраняем текстуру
	var dir = "user://generated"
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_absolute(dir)
	
	var filename = "img_" + str(Time.get_unix_time_from_system()) + ".png"
	var filepath = dir + "/" + filename
	
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	file.store_buffer(body)
	file.close()
	
	# Создаём спрайт в 3D
	var sprite = Sprite3D.new()
	var texture = ImageTexture.create_from_image(Image.load_from_file(filepath))
	sprite.texture = texture
	
	# Размер спрайта
	var img_size = texture.get_size()
	var scale_factor = 3.0 / max(img_size.x, img_size.y)
	sprite.pixel_size = 0.01
	sprite.scale = Vector3(img_size.x * scale_factor, img_size.y * scale_factor, 1)
	
	# Размещаем перед камерой
	var camera = get_viewport().get_camera_3d()
	if camera:
		sprite.global_position = camera.global_position - camera.global_basis.z * 5
	else:
		sprite.global_position = Vector3(0, 2, 0)
	
	# Смотрим на камеру
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	
	add_child(sprite)
	print("✅ Спрайт создан!")
