extends Node

var http_request: HTTPRequest
var server_url = "http://127.0.0.1:9876"
var model_ready: bool = false
var request_counter: int = 0

signal model_status_changed(ready: bool)
signal generation_done(id: int, original: String, enhanced: String)
signal generation_failed(id: int, error: String)

func _ready():
	http_request = HTTPRequest.new()
	add_child(http_request)
	http_request.request_completed.connect(_on_response)
	check_status()

func check_status():
	http_request.request(server_url + "/status")

func generate(prompt: String) -> int:
	request_counter += 1
	var id = request_counter
	
	var body = JSON.stringify({
		"prompt": prompt,
		"id": id
	})
	
	var headers = ["Content-Type: application/json"]
	http_request.request(
		server_url + "/generate",
		headers,
		HTTPClient.METHOD_POST,
		body
	)
	
	return id

func _on_response(result, response_code, headers, body):
	if response_code != 200:
		generation_failed.emit(0, "Server error: " + str(response_code))
		return
	
	var data = JSON.parse_string(body.get_string_from_utf8())
	
	if data.has("ready"):
		model_ready = data["ready"]
		model_status_changed.emit(model_ready)
	
	elif data.has("enhanced_prompt"):
		generation_done.emit(
			data["id"],
			data["original_prompt"],
			data["enhanced_prompt"]
		)
		
		# Передаём результат в Control
		var root = get_tree().root.get_child(0)
		var control = root.find_child("Control", true, false)
		if control and control.has_method("on_generation_done"):
			control.on_generation_done(data["enhanced_prompt"])
