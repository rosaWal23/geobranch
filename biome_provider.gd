extends RefCounted
# Imports
const perlin = preload("res://perlin.gd")

var main_block: int = 0
var octaves: int = 0
var frequencys: Array[int] = []
var amplitudes: Array[int] = []
var heights: Array[int] = []
var noise_providers: Array[perlin] = []
var main_seed = "220i"
var top_layers = []
var bottom_layers = []
var fixed = []

var feature_set:Dictionary[String,Dictionary] = {}
var feature_placers: Array[Dictionary] = []

func load_biome(config: ConfigFile):
	for section in config.get_sections():
		match section:
			"meta":
				main_block = config.get_value(section,"main_block")
				for i in range(config.get_value(section,"max_height")):
					fixed.append(main_block)
			var check when check.begins_with("octave"):
				noise_providers.append(null)
				frequencys.append(config.get_value(section,"frequency"))
				amplitudes.append(config.get_value(section,"amplitude"))
				heights.append(config.get_value(section,"min_y"))
			var check when check.begins_with("surface_rule"):
				match config.get_value(section,"type"):
					"y_range":
						var block = config.get_value(section,"block")
						for i in range(config.get_value(section,"min"),config.get_value(section,"max")):
							fixed[i] = block
					"top":
						var block = config.get_value(section,"block")
						for i in range(config.get_value(section,"thickness")):
							top_layers.append(block)
					"bottom":
						var block = config.get_value(section,"block")
						for i in range(config.get_value(section,"thickness")):
							bottom_layers.append(block)
			var check when check.begins_with("placer"):
				var placer: Dictionary[String,Variant]
				for key in config.get_section_keys(section):
					placer[key] = config.get_value(section,key)
				feature_placers.append(placer)
			var check when check.begins_with("feature"):
				feature_set[config.get_value(section,"name")] = {
					"type" : config.get_value(section, "type"),
					"block" : config.get_value(section, "block")
				}
	init_providers()

func init_providers():
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(main_seed)
	for i in range(len(noise_providers)):
		noise_providers[i] = perlin.new()
		noise_providers[i].scale_perlin = frequencys[i]
		noise_providers[i].y_range = amplitudes[i]
		noise_providers[i].min_y = heights[i]
		noise_providers[i].seed_perlin = rng.randi_range(0,1000000000)
		
		
func get_height(x,z):
	var height: int = 0
	for provider in noise_providers:
		height += provider.get_value(x,z)
	return height

func make_slice(height):
	var slice = fixed.slice(0,height)
	for i in range(len(bottom_layers)):
		slice[i] = bottom_layers[i]
	for i in range(len(top_layers)):
		slice[-1-i] = top_layers[i]
	return slice
	
	
func get_vegetation_chunk(chunk_x: int,chunk_z: int,chunksize: int):
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(main_seed+str(chunk_x)+":"+str(chunk_z))
	var features = {}
	var blocks: Dictionary[Vector3i,int] = {}
	for placer in feature_placers:
		match placer["type"]:
			"grid":
				for x in floor(chunksize/placer["grid_size"]):
					for z in floor(chunksize/placer["grid_size"]):
						if rng.randf() < placer["chance"]:
							features[Vector2i(placer["grid_size"]*x,placer["grid_size"]*z)] = placer["feature_id"]
			"j_grid":
				for x in floor(chunksize/placer["grid_size"]):
					for z in floor(chunksize/placer["grid_size"]):
						if rng.randf() < placer["chance"]:
							features[Vector2i(placer["grid_size"]*x+rng.randi_range(-placer["random_offset"],placer["random_offset"]),placer["grid_size"]*z+rng.randi_range(-placer["random_offset"],placer["random_offset"]))] = placer["feature_id"]
	for key in features:
		match feature_set[features[key]]["type"]:
			"simple_block":
				blocks[Vector3i(chunk_x*chunksize+key.x,get_height(chunk_x*chunksize+key.x,chunk_z*chunksize+key.y),chunk_z*chunksize+key.y)] = feature_set[features[key]]["block"]
	return blocks
		
