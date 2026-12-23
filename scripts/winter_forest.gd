extends RefCounted

const T = preload("res://scripts/pattern/topology.gd")
const Renderer = preload("res://scripts/pattern/component_renderer.gd")
const LARGE = preload("res://assets/themes/christmas_joy/forest/W_green_fir_large_255.png")
const SMALL = preload("res://assets/themes/christmas_joy/forest/W_green_fir_medium_255.png")
const TREE = preload("res://assets/themes/christmas_joy/forest/W_green_decorated_tree_510.png")
const ICE = preload("res://assets/themes/christmas_joy/forest/W_green_lake_modular_ice.png")
const SNOW = preload("res://assets/themes/christmas_joy/village/W01_blue_snow_background_2295.png")

var trees := {}
var lake := {}
var depth_layout := {}
var depth_size := 0
var flooded := {}
var added := {}
var surface := {}
var understory := {}
var fir_ink := Renderer.material(preload("res://shaders/winter_firs.gdshader"))
var lake_ink := Renderer.material(preload("res://shaders/winter_lake.gdshader"), {
	"snow": SNOW,
	"outer_bank": preload("res://assets/themes/christmas_joy/forest/W_green_lake_modular_outer_NW.png"),
	"inner_bank": preload("res://assets/themes/christmas_joy/forest/W_green_lake_modular_inner_NW.png"),
	"straight_bank": preload("res://assets/themes/christmas_joy/forest/W_green_lake_modular_straight_N.png")
})

func plan(features: Dictionary, cells: Dictionary, preserve: bool, previous: Array):
	if not preserve:
		trees.clear()
		surface.clear()
		understory.clear()
	added.clear()
	for p in cells:
		if not surface.has(p):
			added[p] = true
			if T.value(previous,p)==1: understory[p]=true
	for p in understory.keys():
		if not cells.has(p): understory.erase(p)
	var free := cells.duplicate()
	var previous_lake := lake
	lake = {}
	flooded.clear()
	# Reserve all surviving trees first, including both sides of a merge.
	for origin in trees.keys():
		if not features.has(origin) or features[origin].color != 1:
			trees.erase(origin)
		else:
			for p in features[origin].cells: free.erase(p)
	for group in T.connected_formations(features,1):
		# A standalone square stays snowy. Every cell in a tier-three
		# formation freezes, including the original tree footprints.
		if group.origins.size() > 1:
			for p in group.cells:
				lake[p] = true
				if surface.has(p) and not previous_lake.has(p): flooded[p] = true
		if group.origins.any(func(o): return trees.has(o)): continue
		# Simultaneous squares use the first free origin in reading order.
		for origin in T.sorted_cells(group.origins):
			if not features[origin].cells.all(func(p): return free.has(p)): continue
			trees[origin] = true
			for p in features[origin].cells: free.erase(p)
			break

	surface = cells.duplicate()

# Sample distance to exposed cell edges once on a layout change. Linear
# filtering interpolates across tile seams, including around inside corners.
func _depth_map(n: int) -> ImageTexture:
	const SAMPLES := 4
	var edge := n*SAMPLES+1
	var field := Image.create(edge,edge,false,Image.FORMAT_R8)
	# Contributions saturate two cells inland, so only visit samples in
	# that radius on the ice side of each exposed segment.
	field.fill(Color.WHITE)
	const RADIUS := SAMPLES*2
	for p: Vector2i in lake:
		for d: Vector2i in T.DIRECTIONS:
			if lake.has(p+d): continue
			var tangent := Vector2i(-d.y,d.x)
			var start := p*SAMPLES+(Vector2i.ONE+d-tangent)*(SAMPLES/2)
			for along in range(-RADIUS+1,SAMPLES+RADIUS):
				var gap := along-clampi(along,0,SAMPLES)
				for inward in RADIUS:
					var pixel := start+tangent*along-d*inward
					if pixel.x<0 or pixel.y<0 or pixel.x>=edge or pixel.y>=edge: continue
					var depth := sqrt(float(gap*gap+inward*inward))/RADIUS
					if depth<field.get_pixelv(pixel).r: field.set_pixelv(pixel,Color(depth,0,0))
	return ImageTexture.create_from_image(field)

func parts(grid: Array, ground: Dictionary, roofs: Dictionary, pixels: int):
	var n := grid.size()
	if n == 0: return
	var mask := Image.create(n,n,false,Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			if grid[y][x] == 0: continue
			var p := Vector2i(x,y)
			mask.set_pixelv(p,Color(1,float(surface.has(p)),float(lake.has(p)),float(flooded.has(p))))
			if grid[y][x] == 1 and (not surface.has(p) or understory.has(p)): _firs(p,ground,pixels)
	if not lake.is_empty() and (depth_size!=n or depth_layout!=lake):
		lake_ink.set_shader_parameter("depth_map",_depth_map(n))
		depth_layout = lake.duplicate()
		depth_size = n
	var layout := ImageTexture.create_from_image(mask)
	for ink in [fir_ink,lake_ink]:
		ink.set_shader_parameter("layout_mask",layout)
		ink.set_shader_parameter("revealing",false)
	for origin in trees:
		roofs["tree/"+str(origin)] = {"asset":TREE,"position_cells":Vector2(origin)+Vector2.ONE,
			"pixels_per_cell":pixels,"scale":Vector2.ONE*0.88,"use_parent_material":true,"lifecycle":"external"}
	if not surface.is_empty():
		ground["green_surface"] = {"asset":ICE,"position_cells":Vector2.ONE*n*0.5,
			"pixels_per_cell":pixels,"scale":Vector2.ONE*n,"material":lake_ink,"lifecycle":"external"}

func _firs(p: Vector2i, ground: Dictionary, pixels: int):
	# A cell-local seed keeps the whole stand fixed through resize, save and undo.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["winter-firs",p.x,p.y])
	var large := rng.randi_range(1,2)
	var count := large + rng.randi_range(0,2)
	var angle := rng.randf_range(0,TAU)
	for i in count:
		var big := i < large
		var radius := 0.06 if count == 1 else rng.randf_range(0.255,0.305)
		var slot := 2 if count == 4 and i == 1 else (1 if count == 4 and i == 2 else i)
		var offset := Vector2.from_angle(angle+TAU*slot/count)*radius
		var scale := rng.randf_range(0.95,1.05) if big else rng.randf_range(0.70,1.0)
		ground["fir/%s/%d"%[p,i]] = {
			"asset": LARGE if big else SMALL, "pixels_per_cell":pixels,
			"position_cells":Vector2(p)+Vector2.ONE*0.5+offset,
			"rotation_radians":rng.randf_range(0,TAU),"flip_h":rng.randf()<0.5,
			"scale":Vector2.ONE*scale,"z_index":-1,"material":fir_ink,"lifecycle":"external"}
