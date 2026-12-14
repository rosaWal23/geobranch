extends Node3D
@export var speed: float = 40.0
@export var mouse_sensitivity: float = .01
var caught: bool = true
var debug: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	DirAccess.make_dir_absolute("user://screenshot")


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var direction := Vector3.ZERO
	
	if Input.is_action_pressed("Forward"):
		direction += Vector3(0,0,-1).rotated(Vector3(0,1,0),global_rotation.y)
	if Input.is_action_pressed("Backward"):
		direction += Vector3(0,0,1).rotated(Vector3(0,1,0),global_rotation.y)
	if Input.is_action_pressed("Leftward"):
		direction += Vector3(-1,0,0).rotated(Vector3(0,1,0),global_rotation.y)
	if Input.is_action_pressed("Rightward"):
		direction += Vector3(1,0,0).rotated(Vector3(0,1,0),global_rotation.y)
	if Input.is_action_pressed("Upward"):
		direction += Vector3(0,1,0)
	if Input.is_action_pressed("Downward"):
		direction += Vector3(0,-1,0)
	if Input.is_action_just_pressed("ESC"):
		caught = !caught
		if caught:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Input.is_action_just_pressed("Debug"):
		debug = !debug
	if Input.is_action_just_pressed("Screenshot"):
		get_viewport().get_texture().get_image().save_png(("user://screenshot/%s-%s.png" % [Time.get_datetime_string_from_system().replace(":","-"),roundi((Time.get_unix_time_from_system()-floor(Time.get_unix_time_from_system()))*100)]))
	
	direction = direction.normalized()
	position += direction*speed*delta

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if caught:
			rotate_y(-event.relative.x*mouse_sensitivity)
			global_rotation.x = clamp(rotation.x-event.relative.y*mouse_sensitivity,deg_to_rad(-89),deg_to_rad(89))
