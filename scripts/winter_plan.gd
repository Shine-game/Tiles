extends RefCounted

const T = preload("res://scripts/pattern/topology.gd")
const D = T.DIRECTIONS
var rng := RandomNumberGenerator.new()
var plots: Dictionary
var gates: Dictionary
var porches: Dictionary
var added := {}
var edges := {}

func _init():
	rng.randomize()
	for design in ["N","S"]:
		for turn in 4:
			for flip in 2:
				var sides := [0,0,0,0] # X, straight, overhang = 0,1,2
				sides[(turn+2 if design=="N" else turn)%4] = 1
				sides[(turn if design=="N" else turn+1+2*flip)%4] = 2
				edges[design+str(turn)+("m" if flip else "")] = sides
	for i in 4: edges["C"+str(i)] = edges["N"+str(i)]

func groups(cells: Dictionary) -> Array:
	var result := []
	var todo := cells.duplicate()
	while not todo.is_empty():
		var queue := [todo.keys()[0]]
		todo.erase(queue[0])
		var index := 0
		while index<queue.size():
			var p: Vector2i = queue[index]
			index+=1
			for d in D:
				if todo.erase(p+d): queue.append(p+d)
		result.append(queue)
	return result

func plan(state: Dictionary, mouths: Dictionary, doors: Dictionary, before: Array):
	plots = state
	gates = mouths
	porches = doors
	added.clear()
	for p in porches.keys():
		if not plots.has(p): porches.erase(p)
	for region in groups(gates):
		var fresh := []
		var old := {}
		for p in region:
			if plots.has(p): old[p]=true
			else:
				fresh.append(p)
				added[p]=true
		if fresh.is_empty(): continue
		if old.is_empty() and fresh.size()==4:
			for p in fresh: plots[p] = "" if gates[p] else "?"
		else: _expand(fresh,old,before)
	var new_houses := {}
	for p in added:
		if plots[p]=="?": new_houses[p]=true
	for block in groups(new_houses): _orient(block)
	_place_porches()

# For each gap between old regions, cover every transverse strip. One complete
# crossing and two staggered approaches can thus receive the same score.
func _bridges(old: Dictionary, fresh: Array) -> Array:
	var ids := {}
	var regions := groups(old)
	if regions.size()<2: return []
	for i in regions.size():
		for p in regions[i]: ids[p]=i
	var strips := {}
	for p: Vector2i in old:
		for d in [Vector2i.RIGHT,Vector2i.DOWN]:
			var q: Vector2i = p+d
			var gap := []
			while q in fresh:
				gap.append(q)
				q+=d
			if gap.is_empty() or not ids.has(q) or ids[q]==ids[p]: continue
			for c in gap:
				var key := Vector4i(ids[p],ids[q],d.x,c.x if d.x else c.y)
				if not strips.has(key): strips[key]=[]
				strips[key].append(c)
	return strips.values()

# A negative cost forbids houses. Yard violations are a last resort.
func _cost(state: Dictionary, p: Vector2i, bridge: bool) -> int:
	var house: bool = state[p]
	var cost := 0
	for i in 4:
		var a: Vector2i = D[i]
		var b: Vector2i = D[(i+1)%4]
		if state.get(p+a)==house and state.get(p+b)==house and state.get(p+a+b)==house:
			if house: return -1
			cost+=1000
	for d in [Vector2i.RIGHT,Vector2i.DOWN]:
		var length := 1
		for sign_ in [-1,1]:
			var q: Vector2i = p+d*sign_
			while state.get(q)==house:
				length+=1
				q+=d*sign_
		if length>=4:
			if house and (length>4 or not bridge): return -1
			cost+=1 if house else 1000
	return cost

func _expand(fresh: Array, old: Dictionary, before: Array):
	var strips := _bridges(old,fresh)
	var crossing := {}
	for strip in strips:
		for p in strip: crossing[p]=true
	var state := {}
	var houses := 0
	for p in old:
		state[p]=plots[p]!=""
		if state[p]: houses+=1
	var correction := 0.4*(2.0/3.0-float(houses)/old.size()) if old.size() else 0.0
	var choices := []
	var odds := {}
	for p in fresh:
		if gates[p]: state[p]=false
		else:
			choices.append(p)
			var base := 1.0/3.0 if T.value(before,p)==2 else 2.0/3.0
			odds[p]=clampf(base+correction,0.1,0.9)
	# Include locked houses and mandatory yards in the village-wide target.
	var target := roundi((old.size()+fresh.size())*2.0/3.0)
	var balanced_single := fresh.size()==1 and houses*3==old.size()*2
	var best := {}
	var lowest := 2147483647
	var total := 0.0
	# Exhaust small moves. Bound work for large simultaneous fills or old saves.
	var exact := choices.size()<=11
	var count := (1<<choices.size()) if exact else 48
	# Try the closest counts first and skip counts that cannot improve the
	# best legal layout. This also keeps full-board restoration inexpensive.
	var buckets := {}
	for mask in count:
		var distance := 0
		if exact and not balanced_single:
			var bits: int = mask
			var n := houses
			while bits:
				bits &= bits-1
				n+=1
			distance=absi(n-target)
		if not buckets.has(distance): buckets[distance]=[]
		buckets[distance].append(mask)
	var distances := buckets.keys()
	distances.sort()
	for distance in distances:
		if distance>lowest: break
		for mask: int in buckets[distance]:
			for p in choices: state.erase(p)
			var placed := houses
			var weight := 1.0
			var cost := 0
			var start := 0 if exact else rng.randi_range(0,choices.size()-1)
			for j in choices.size():
				var i := (j+start)%choices.size()
				var p: Vector2i = choices[i]
				var chance: float = odds[p]
				state[p]=bool(mask & (1<<i)) if exact else rng.randf()<chance
				var penalty := _cost(state,p,crossing.has(p))
				if not exact and (penalty<0 or penalty>=1000):
					state[p]=not state[p]
					penalty=_cost(state,p,crossing.has(p))
					if penalty<0:
						state[p]=false
						penalty=_cost(state,p,false)
				if penalty<0:
					cost=2147483647
					break
				if state[p]: placed+=1
				cost+=penalty
				if exact: weight*=chance if state[p] else 1.0-chance
			if cost==2147483647: continue
			for strip in strips:
				if not strip.any(func(c): return state[c]): cost+=100
			# Compare completed layouts before sampling by path preference.
			# A single addition to an already balanced village keeps its usual odds.
			cost=cost*128+(0 if balanced_single else absi(placed-target))
			if cost>lowest: continue
			if cost<lowest:
				total=0.0
				lowest=cost
			total+=weight
			if rng.randf()*total<weight: best=state.duplicate()
	for p in fresh: plots[p]="?" if best[p] else ""

# Only sides facing unplanned houses affect future scores. Keep the best
# layout for each distinct set of those sides, breaking ties randomly.
func _orient(block: Array):
	var plans := [{"codes":[],"score":0.0}]
	var pending := []
	for n in block.size():
		var p: Vector2i = block[n]
		var options := []
		pending=pending.filter(func(link): return link[2]>n)
		for i in 4:
			var neighbor := block.find(p+D[i])
			if neighbor>n: pending.append([n,i,neighbor])
		for code: String in edges:
			if code[0]=="C": continue
			var score := 0
			var porch := false
			var links := []
			for i in 4:
				var q: Vector2i = p+D[i]
				var side: int = edges[code][i]
				if not plots.has(q):
					if not (gates[p] & (1<<i)): score += [2,-3,-1][side]
				elif plots[q]=="":
					if side==0: porch=true
				elif side!=0:
					if plots[q]=="?":
						var index := block.find(q)
						if index<n: links.append([index,(i+2)%4,side])
					elif edges[plots[q]][(i+2)%4]==side: score+=3
			options.append([code,score+(3 if porch else 0),links])
		var best := {}
		for plan in plans:
			for opt in options:
				var points: int = int(plan.score)+opt[1]
				for link in opt[2]:
					if edges[plan.codes[link[0]]][link[1]]==link[2]: points+=3
				var key := 0
				for link in pending:
					var code: String = opt[0] if link[0]==n else plan.codes[link[0]]
					key=key*3+edges[code][link[1]]
				var score := points+rng.randf()*0.99
				if not best.has(key) or score>best[key].score:
					best[key]={"codes":plan.codes+[opt[0]],"score":score}
		plans=best.values()
		# Bound frame time for very wide simultaneous builds.
		if plans.size()>256:
			plans.sort_custom(func(a,b): return a.score>b.score)
			plans.resize(256)
	for i in block.size(): plots[block[i]]=plans[0].codes[i]

func _place_porches():
	var yards := {}
	for p in plots:
		if plots[p]=="": yards[p]=true
	var scores := {}
	for area in groups(yards):
		var value: int = area.size()+(2 if area.any(func(c): return gates[c]!=0) else 0)
		for p in area: scores[p]=value
	for p: Vector2i in plots:
		if plots[p]=="" or porches.has(p): continue
		var best := 0
		for i in 4:
			if edges[plots[p]][i]!=0: continue
			var score: int = scores.get(p+D[i],0)
			if score>best or (score>0 and score==best and rng.randf()<0.5):
				best=score
				porches[p]=i
