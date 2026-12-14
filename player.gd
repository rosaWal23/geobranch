extends Node3D
#configs
@export var speed: float = 40.0
@export var mouse_sensitivity: float = .01
#globals
var caught: bool = true
var debug: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#hides the mouse and locks it to the center of the screen for 3d camera rotation
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	#prep screenshot directory
	DirAccess.make_dir_absolute("user://screenshot")


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	
	# empty vector which will be modified for movment
	var direction := Vector3.ZERO
	# handle movment key input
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
	#uncapture or recapure the mouse on press of [ESC]
	if Input.is_action_just_pressed("ESC"):
		caught = !caught
		if caught:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	#Toggle Debug on press of [F3]
	if Input.is_action_just_pressed("Debug"):
		debug = !debug
	#Take a screenshot and save it to disk if [P] is pressed
	if Input.is_action_just_pressed("Screenshot"):
		get_viewport().get_texture().get_image().save_png(("user://screenshot/%s-%s.png" % [Time.get_datetime_string_from_system().replace(":","-"),roundi((Time.get_unix_time_from_system()-floor(Time.get_unix_time_from_system()))*100)]))
	
	#apply movment
	direction = direction.normalized()
	position += direction*speed*delta

#handle mouse input
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if caught:
			rotate_y(-event.relative.x*mouse_sensitivity)
			global_rotation.x = clamp(rotation.x-event.relative.y*mouse_sensitivity,deg_to_rad(-89),deg_to_rad(89))
