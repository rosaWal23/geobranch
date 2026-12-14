extends RichTextLabel
#connect to the player for position and the generator for biome debug
@onready var generator: Node = $"../../../GridMap/Generator"
@onready var player: Node3D = $"../../../Player"
#globals
var fps_history: Array = []
var time_history: Array = []
#config
var window = 5
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	#get current FPS and Time
	var fps = Engine.get_frames_per_second()
	var time = Time.get_ticks_msec()/1000.0
	#append them to lists
	fps_history.append(fps)
	time_history.append(time)
	#remove all entrys which lie back more than _window_ seconds
	while fps_history && (time - time_history[0]) > window:
		fps_history.pop_front()
		time_history.pop_front()
	#find the FPS peak and Low
	var min_fps = fps_history.min()
	var max_fps = fps_history.max()
	#write the debug string to the RTL if debug is enabled otherwise write an empty string
	if player.debug:
		text = "FPS: %d\n5s Low: %d\n 5s High %d\n" % [fps,min_fps,max_fps] + generator.current_biome + "\n" + str(generator.current_noise)
	else:
		text = ""
