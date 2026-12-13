extends Node
@onready var grid_map: GridMap = $".."
@onready var player: Node3D = $"../../Player"
const perlin = preload("res://perlin.gd")
const BiomeProvider = preload("res://biome_provider.gd")
const chunksize: int = 8
const render_distance: int = 10
var biome_providers: Array[BiomeProvider]
var biome_ranges: Array[Array]
var temperature = perlin.new()
var continentalness = perlin.new()
var erosion = perlin.new()
var generated_chunks: Dictionary = {}
var chunk_queue: Array = []
var seed: int = 03345794320
var current_biome: String = ""
var current_noise: Vector3


func generate_chunk(chunk_x: int,chunk_z: int):
	var offset_x = chunk_x * chunksize
	var offset_z = chunk_z * chunksize
	var heights: Dictionary[Vector2i,int] = {}
	for x in range(offset_x,offset_x+chunksize,1):
		for z in range(offset_z,offset_z+chunksize,1):
			var data = get_biome(Vector3(temperature.get_value(x,z),continentalness.get_value(x,z),erosion.get_value(x,z)))
			var height = 0
			for key in data["noise"]:
				height += biome_providers[key].get_height(x,z) * data["noise"][key]
				heights[Vector2i(x,z)] = height
			var slice =  biome_providers[data["biome"]].make_slice(height)
			for y in slice.size():
				grid_map.set_cell_item(Vector3i(x,y,z),slice[y])
	var x = offset_x + 0.5*chunksize
	var z = offset_z + 0.5*chunksize
	var vegetation = biome_providers[get_biome(Vector3(temperature.get_value(x,z),continentalness.get_value(x,z),erosion.get_value(x,z)))["biome"]].get_vegetation_chunk(chunk_x,chunk_z,chunksize)
	for key in vegetation:
		grid_map.set_cell_item(Vector3i(key.x,heights.get(key,-100),key.y),vegetation[key])



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	seed = hash(Time.get_unix_time_from_system())
	var config = ConfigFile.new()
	config.load("res://pack_default/Biome/meta.cfg")
	for section in config.get_sections():
		var config_biome = ConfigFile.new()
		biome_providers.append(BiomeProvider.new())
		config_biome.load("res://pack_default/Biome/%s.cfg" % section)
		biome_providers[-1].main_seed = str(hash(section) ^ hash(seed))
		biome_providers[-1].load_biome(config_biome)
		biome_ranges.append([config.get_value(section,"Temperature"),config.get_value(section,"Continentalness"),config.get_value(section,"Erosion")])


	temperature.seed_perlin = str(hash("socke") ^ hash(seed))
	temperature.scale_perlin = 700
	
	continentalness.seed_perlin = str(hash("section") ^ hash(seed))
	continentalness.scale_perlin = 700
	
	erosion.seed_perlin = str(hash("schuh") ^ hash(seed))
	erosion.scale_perlin = 700
	
	grid_map.cell_octant_size = 32
 

func get_biome(noise_value: Vector3 = Vector3(0,0,0)):
	var closest_biome = 0
	var distances = []
	var min_distance = 99999
	for i in biome_providers.size():
		var closest_x = clamp(noise_value.x,biome_ranges[i][0][0],biome_ranges[i][0][1])
		var closest_y = clamp(noise_value.y,biome_ranges[i][1][0],biome_ranges[i][1][1])
		var closest_z = clamp(noise_value.z,biome_ranges[i][2][0],biome_ranges[i][2][1])
		
		var distance = noise_value.distance_to(Vector3(closest_x,closest_y,closest_z))
		distances.append(distance)
		if distance < min_distance:
			min_distance = distance
			closest_biome = i
	if is_zero_approx(min_distance):
		return {"biome": closest_biome, "noise": {closest_biome: 1.0}}
	var threshhold = min_distance * 1.2
	var gap = threshhold-min_distance
	var interpolate_biomes = {}
	var running_sum = 0.0
	for i in biome_providers.size():
		if distances[i] <= threshhold:
			interpolate_biomes[i] = gap-(distances[i]-min_distance)
			running_sum += gap-(distances[i]-min_distance)
	var running_sum_new = 0.0
	for key in interpolate_biomes:
		interpolate_biomes[key] = interpolate_biomes[key]/running_sum
		interpolate_biomes[key] = -2*interpolate_biomes[key]**3+3*interpolate_biomes[key]**2
		running_sum_new += interpolate_biomes[key]
	for key in interpolate_biomes:
		interpolate_biomes[key] = interpolate_biomes[key]/running_sum_new
	return{"biome":closest_biome,"noise":interpolate_biomes}


func _process(delta: float) -> void:
	var player_chunk_x: int = floor(player.position.x/chunksize)
	var player_chunk_z: int = floor(player.position.z/chunksize)
	current_noise = Vector3(temperature.get_value(player.position.x,player.position.z),continentalness.get_value(player.position.x,player.position.z),erosion.get_value(player.position.x,player.position.z))
	current_biome = str(get_biome(current_noise))
	for chunk_x in range(player_chunk_x-render_distance,player_chunk_x+render_distance,1):
		for chunk_z in range(player_chunk_z-render_distance, player_chunk_z+render_distance,1):
			if not generated_chunks.has(Vector2i(chunk_x,chunk_z)):
				chunk_queue.append([chunk_x,chunk_z])
				generated_chunks[Vector2i(chunk_x,chunk_z)] = true
	if chunk_queue:
		for i in range(min(len(chunk_queue),5)):
			generate_chunk(chunk_queue[0][0],chunk_queue[0][1])
			chunk_queue.pop_front()
