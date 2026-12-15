extends RefCounted
# Imports
const perlin = preload("res://perlin.gd")

#variables to load the config into
var main_block: int = 0
var octaves: int = 0
var frequencys: Array[int] = []
var amplitudes: Array[int] = []
var heights: Array[int] = []
var top_layers = [] #layers of block to always place at the top of collumns
var bottom_layers = [] #layers of block to always place at the bottom of collumns
var fixed = [] #block which are placed if not overwriten by the previous two
var feature_set:Dictionary[String,Dictionary] = {}
var feature_placers: Array[Dictionary] = []

#place for the noise providers to go
var noise_providers: Array[perlin] = []

#to be set by the script instanciating this
var main_seed = ""

#function that loads a biome from a config and calls the one that creates all the noiseproviders
func load_biome(config: ConfigFile):
	#itterate over all parts of the biome config
	for section in config.get_sections():
		match section:
			"meta": #block that contains the main info about the Biome
				main_block = config.get_value(section,"main_block") #the main block is the default block if not overwritten by Surface rules
				#create array of blocks which gets sliced for the block collums later
				for i in range(config.get_value(section,"max_height")):
					fixed.append(main_block)
					
			var check when check.begins_with("octave"): #config-blocks that define noise oktaves
				noise_providers.append(null) #create a space for the noise provider
				#append the configs of the provider to the lists
				frequencys.append(config.get_value(section,"frequency"))
				amplitudes.append(config.get_value(section,"amplitude"))
				heights.append(config.get_value(section,"min_y"))
				
			var check when check.begins_with("surface_rule"): #config blocks that define surface rules which can change which block gets placed where
				match config.get_value(section,"type"): #find out which type of surface rule were dealing with
					"y_range": #a certain range of y-levels will always be smt.
						var block = config.get_value(section,"block") #read which block to override with
						#replace the affected y-levels in the array which gets sliced later
						for i in range(config.get_value(section,"min"),config.get_value(section,"max")):
							fixed[i] = block
							
					"top": #affects the topmost blocks
						var block = config.get_value(section,"block") #read which block to override with
						#add them to the apropiate list
						for i in range(config.get_value(section,"thickness")):
							top_layers.append(block)
							
					"bottom":
						var block = config.get_value(section,"block") #read which block to override with
						#add them to the apropiate list
						for i in range(config.get_value(section,"thickness")):
							bottom_layers.append(block)
							
			var check when check.begins_with("placer"): #config-blocks which dictate how vegetation is placed
				#just transfer the config straight to a Dictionarry stored in an Array
				var placer: Dictionary[String,Variant]
				for key in config.get_section_keys(section):
					placer[key] = config.get_value(section,key)
				feature_placers.append(placer)
				
			var check when check.begins_with("feature"): #the actual vegetaition features
				#write the config into a Dictionary of Dictionarys where its name is the main key 
				feature_set[config.get_value(section,"name")] = {
					"type" : config.get_value(section, "type"),
					"block" : config.get_value(section, "block")
				}
	init_providers()

#funktion that creates and configures all the noise provider
func init_providers():
	#create rng for assaining seeds to the noise Providers
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(main_seed)
	#itterate over all noisproviders to be created
	for i in range(len(noise_providers)):
		#make the provider
		noise_providers[i] = perlin.new()
		#configure it
		noise_providers[i].scale_perlin = frequencys[i]
		noise_providers[i].y_range = amplitudes[i]
		noise_providers[i].min_y = heights[i]
		#assign it a pseudorandom seed
		noise_providers[i].seed_perlin = rng.randi_range(0,1000000000)
		
#return the height the biome would have at position x, z
func get_height(x,z):
	#sum the values of all noise providers
	var height: int = 0
	for provider in noise_providers:
		height += provider.get_value(x,z)
	return height

#return the blocks which would make up a slice of a certain height
func make_slice(height):
	#slice the apropriate part out of the fixed array
	var slice = fixed.slice(0,height)
	#replace bottom most ones with the bottom layers
	for i in range(len(bottom_layers)):
		slice[i] = bottom_layers[i]
	#replace top most ones with the top layers
	for i in range(len(top_layers)):
		slice[-1-i] = top_layers[i]
	return slice
	
#return the vegetaion a certain chunk would have if it was made of this biome
#we are using a dirty workaround here of just placing the vegetation of the chunkcenters biome for the hole biome
func get_vegetation_chunk(chunk_x: int,chunk_z: int,chunksize: int):
	#create RNG and configure it based on the main seed and and the chunk coordinates
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(main_seed+str(chunk_x)+":"+str(chunk_z))
	
	var features = {} #features to be blaced
	var blocks: Dictionary[Vector2i,int] = {} #acctuall blocks that shoud be placed
	#iterate over all placer
	for placer in feature_placers:
		match placer["type"]: #handle the different types of placer
			"grid": #just a straight grid with a chance to discard certain features
				#construct the grid
				for x in floor(chunksize/placer["grid_size"]):
					for z in floor(chunksize/placer["grid_size"]):
						#discard some of them based on the chance
						if rng.randf() < placer["chance"]:
							#write the feature to the list of features to be placed
							features[Vector2i(placer["grid_size"]*x,placer["grid_size"]*z)] = placer["feature_id"]
			"j_grid": #a straight grid where each point is randomly offset with a chance to discard certain features
				#construct the grid
				for x in floor(chunksize/placer["grid_size"]):
					for z in floor(chunksize/placer["grid_size"]):
						#discard some of them based on the chance
						if rng.randf() < placer["chance"]:
							#write the feature to the list of features to be placed also the random offset gets applied here
							features[Vector2i(placer["grid_size"]*x+rng.randi_range(-placer["random_offset"],placer["random_offset"]),placer["grid_size"]*z+rng.randi_range(-placer["random_offset"],placer["random_offset"]))] = placer["feature_id"]
	#itterate over all features to be placed
	for key in features:
		match feature_set[features[key]]["type"]: #figure out which type of feature it is (only 1 type is acctually implemented due to time constraints)
			"simple_block": #just a singular block that gets placed on top of the surface
				blocks[Vector2i(chunk_x*chunksize+key.x,chunk_z*chunksize+key.y)] = feature_set[features[key]]["block"]
	return blocks
		
