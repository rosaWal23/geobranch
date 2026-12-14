extends Node
#links to other nodes
@onready var grid_map: GridMap = $".."
@onready var player: Node3D = $"../../Player"
#imports
const perlin = preload("res://perlin.gd")
const BiomeProvider = preload("res://biome_provider.gd")
#engine config
const chunksize: int = 8
const render_distance: int = 10
#global vars
var biome_providers: Array[BiomeProvider]
var biome_ranges: Array[Array]
var biome_num_ids = {}
var temperature = perlin.new()
var continentalness = perlin.new()
var erosion = perlin.new()
var generated_chunks: Dictionary = {}
var chunk_queue: Array = []
var seed: int = 03345794320
var current_biome: String = ""
var current_noise: Vector3

#generates a chunk at a certain chunk position eg. 1. Chunk to the left 45. Chunk foreward
func generate_chunk(chunk_x: int,chunk_z: int):
	#convert chunk-coordinates to absolute
	var offset_x = chunk_x * chunksize
	var offset_z = chunk_z * chunksize
	#prep list for later lookup
	var heights: Dictionary[Vector2i,int] = {}
	for x in range(offset_x,offset_x+chunksize,1):   #itterate over all vertical collums in the chunk for the terrain
		for z in range(offset_z,offset_z+chunksize,1):
			#figure out which biome to place
			var data = get_biome(Vector3(temperature.get_value(x,z),continentalness.get_value(x,z),erosion.get_value(x,z)))
			var height = 0
			#sum over all neccecarry noises for interpolation
			for key in data["noise"]:
				height += biome_providers[key].get_height(x,z) * data["noise"][key]
				heights[Vector2i(x,z)] = height
			#make vertical slice using prominent Biome
			var slice =  biome_providers[data["biome"]].make_slice(height)
			#place the slice in world
			for y in slice.size():
				grid_map.set_cell_item(Vector3i(x,y,z),slice[y])
	#get chunkcenter in absolute coordinates
	var x = offset_x + 0.5*chunksize
	var z = offset_z + 0.5*chunksize
	#ask the prominent biomeprovider about the vegetation in this chunk
	#we place vegetation of the biome in the center across the entire biome for ease of implemetation
	#chunksize is small enough for this to not really matter
	var vegetation = biome_providers[get_biome(Vector3(temperature.get_value(x,z),continentalness.get_value(x,z),erosion.get_value(x,z)))["biome"]].get_vegetation_chunk(chunk_x,chunk_z,chunksize)
	#projekt the vegetation to the terrain and place it
	for key in vegetation:
		grid_map.set_cell_item(Vector3i(key.x,heights.get(key,-100),key.y),vegetation[key])



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#psedorandom seed at each startup
	seed = hash(Time.get_unix_time_from_system())
	#load config file which defines which biomes exist and where
	var config = ConfigFile.new()
	config.load("res://pack_default/Biome/meta.cfg")
	#load biome specific config and create its biomeprovider
	var biome_counter = 0
	for section in config.get_sections():
		#get the config from the file
		var config_biome = ConfigFile.new()
		config_biome.load("res://pack_default/Biome/%s.cfg" % section)
		#create the biome provider
		biome_providers.append(BiomeProvider.new())
		#set the seed of the biome provider dependent of the biome name and the main seed
		biome_providers[-1].main_seed = str(hash(section) ^ hash(seed))
		#tell the biome provider to load its biome from the config file
		biome_providers[-1].load_biome(config_biome)
		#save where this biome appears
		biome_ranges.append([config.get_value(section,"Temperature"),config.get_value(section,"Continentalness"),config.get_value(section,"Erosion")])
		biome_num_ids[biome_counter] = section
		biome_counter += 1

	#initiate the perlin-seeds for the 3d Noise space which decides where to place which biome
	temperature.seed_perlin = str(hash("socke") ^ hash(seed))
	temperature.scale_perlin = 700
	continentalness.seed_perlin = str(hash("section") ^ hash(seed))
	continentalness.scale_perlin = 700
	erosion.seed_perlin = str(hash("schuh") ^ hash(seed))
	erosion.scale_perlin = 700
	
	#makes it so rendering submits larger batches which increases performance
	grid_map.cell_octant_size = 32
 
#figure out which biome is present at a certain block
func get_biome(noise_value: Vector3 = Vector3(0,0,0)):
	var closest_biome = 0
	var distances = []
	var min_distance = 99999
	#itterate over all biomes
	for i in biome_providers.size():
		#find the shortest distance between the biome box and the point we are asking about
		var closest_x = clamp(noise_value.x,biome_ranges[i][0][0],biome_ranges[i][0][1])
		var closest_y = clamp(noise_value.y,biome_ranges[i][1][0],biome_ranges[i][1][1])
		var closest_z = clamp(noise_value.z,biome_ranges[i][2][0],biome_ranges[i][2][1])
		var distance = noise_value.distance_to(Vector3(closest_x,closest_y,closest_z))
		#save it to a list for later
		distances.append(distance)
		#if it is the shortest make it the prominent biome
		if distance < min_distance:
			min_distance = distance
			closest_biome = i
	#if we are inside one biome just return only that biome
	if is_zero_approx(min_distance):
		return {"biome": closest_biome, "noise": {closest_biome: 1.0}}
	#else figure out what other biomes need to be acounted for for height interpolation
	#also assinges them a weight
	var threshhold = min_distance * 1.6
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
	#return the list of biomes for interpolation along with the prominent biome
	return{"biome":closest_biome,"noise":interpolate_biomes}

#runs every tick (up to 60 times a second)
func _process(delta: float) -> void:
	#find out in which chunk we are
	var player_chunk_x: int = floor(player.position.x/chunksize)
	var player_chunk_z: int = floor(player.position.z/chunksize)
	#generate debug info for the debug screan [F3]
	current_noise = Vector3(temperature.get_value(player.position.x,player.position.z),continentalness.get_value(player.position.x,player.position.z),erosion.get_value(player.position.x,player.position.z))
	var current_biome_data = get_biome(current_noise)
	current_biome = str(biome_num_ids[current_biome_data["biome"]]) + "\n" + str(current_biome_data["noise"])
	#for all chunks around the player check if they are generated if not queue them for generation
	for chunk_x in range(player_chunk_x-render_distance,player_chunk_x+render_distance,1):
		for chunk_z in range(player_chunk_z-render_distance, player_chunk_z+render_distance,1):
			if not generated_chunks.has(Vector2i(chunk_x,chunk_z)):
				chunk_queue.append([chunk_x,chunk_z])
				generated_chunks[Vector2i(chunk_x,chunk_z)] = true
	#generate the first 5 chunks from the queue
	if chunk_queue:
		for i in range(min(len(chunk_queue),5)):
			generate_chunk(chunk_queue[0][0],chunk_queue[0][1])
			chunk_queue.pop_front()
