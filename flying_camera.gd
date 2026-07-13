extends Camera3D

@export var move_speed: float = 15.0
@export var look_speed: float = 0.1

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _input(event):
	# Средняя кнопка мыши (колёсико) — захват для вращения
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	
	# Вращение когда мышь захвачена
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * look_speed * 0.01)
		rotate_object_local(Vector3.RIGHT, -event.relative.y * look_speed * 0.01)

func _process(delta):
	var input = Vector3.ZERO
	
	if Input.is_key_pressed(KEY_W): input.z -= 1
	if Input.is_key_pressed(KEY_S): input.z += 1
	if Input.is_key_pressed(KEY_A): input.x -= 1
	if Input.is_key_pressed(KEY_D): input.x += 1
	if Input.is_key_pressed(KEY_Q): input.y -= 1
	if Input.is_key_pressed(KEY_E): input.y += 1
	
	var speed = move_speed * (2.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	translate(input.normalized() * speed * delta)
