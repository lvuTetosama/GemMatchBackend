extends RefCounted

# 只接收后端已判定的触发格和消除格，不扩大实际消除范围。
const CELL := 46.0
const HOT := Color("ffb64b")
const LIGHT := Color("fff3be")
var flame: Texture2D
var ring: Texture2D
var sources: Array[Vector2] = []
var delays := PackedFloat64Array()
var vectors := PackedVector2Array()
var power := 1.0
var cross := false
var full := false

func reset() -> void:
	sources.clear()
	delays.clear()
	vectors.clear()
	cross = false
	full = false
	power = 1.0

func prepare(canvas, cells: Array, triggers: Array, perfect: bool) -> void:
	reset()
	var rockets := false
	for i in triggers:
		var kind := floori(canvas.board[i]/6.0)
		if kind==3: sources.append(canvas._center(i))
		elif kind==1 or kind==2: rockets = true
	full = perfect
	if full:
		var center: Vector2 = canvas.BOARD.get_center()
		if not canvas.fever and canvas.chain==1 and canvas.first in triggers and canvas.second in triggers:
			center = (canvas._center(canvas.first)+canvas._center(canvas.second))*.5
		sources.assign([center])
		power = 1.56
	elif sources.is_empty():
		return
	else:
		cross = rockets and canvas.chain==1 and canvas.first in triggers and canvas.second in triggers
		if sources.size()==2 and sources[0].distance_to(sources[1])<=CELL:
			sources.assign([(sources[0]+sources[1])*.5])
			power = 1.34
		elif sources.size()>1: power = .86
		elif cross: power = 1.1
	# 由爆心向外扩散。保留事件列表原始索引，落子与碎裂取同一时刻。
	for cell in cells:
		var at: Vector2 = canvas._center(cell)
		var delta := at-sources[0]
		for p in sources:
			if at.distance_squared_to(p)<delta.length_squared(): delta = at-p
		delays.append(minf(.226,delta.length()*.00096))
		vectors.append(delta.normalized())

func active() -> bool:
	return not sources.is_empty()

# 爆发时棋盘只吃一次短促的反冲，计分栏和按钮保持静止。
func recoil(t: float) -> Vector2:
	if t<0 or t>=.16: return Vector2.ZERO
	var result := Vector2(1.55,2.6)*power
	if t<.039: result *= 1.0-1.22*smoothstep(.014,.039,t)
	else: result *= -.22*(1.0-smoothstep(.039,.16,t))
	return (result*2.0).round()*.5

# 在同一个像素网格上裁切帧，靠近边缘的火团绝不越过棋盘铜边。
func _sprite(canvas, tex: Texture2D, tile: int, index: int, center: Vector2, size: float, color: Color) -> void:
	var rect := Rect2((center-Vector2.ONE*size*.5).round(),Vector2.ONE*size)
	var clip: Rect2 = rect.intersection(canvas.BOARD)
	if not clip.has_area(): return
	var from := Vector2(index%6,floori(index/6.0))*tile
	var uv := Rect2(from+(clip.position-rect.position)*(tile/size),clip.size*(tile/size))
	canvas.draw_texture_rect_region(tex,clip,uv,color)

func charge(canvas, t: float) -> void:
	for p in sources:
		for j in 8:
			var n := fposmod(j*.618,1.0)
			var travel := clampf((t-.21*n)/.79,0.0,1.0)
			var d := Vector2.from_angle(j*TAU/8+.16*n)
			var at := p+d*lerpf(50.0+14*n,1.0,travel*travel)
			if not canvas.BOARD.grow(-4).has_point(at): continue
			canvas._glint(at.round(),1,Color(HOT.lerp(LIGHT,t),sin(travel*PI)))
		var r := roundf(3+14*t*t)
		var rect := Rect2(p-Vector2(r,1),Vector2(r*2,2))
		canvas.draw_rect(rect.intersection(canvas.BOARD),Color(LIGHT,t*t))
		canvas._glint(p,1+floori(3*t),Color(LIGHT,t))

# 用原宝石的切面作为弹片。继承爆炸方向，按重力抛落，末段收小并淡出。
func shatter(canvas, j: int, cell: int, gem: int, age: float) -> void:
	if age>.39: return
	var p: Vector2 = canvas._center(cell)
	var v := vectors[j]
	var k := smoothstep(.0,.082,age)
	if k<1.0:
		var scale := 1.045-.33*smoothstep(-.088,0.0,age)-.715*k
		canvas._pose(gem,p+v*(10*k-3*(1.0-k)),Vector2.ONE*scale,.19*k,.07+.64*k,1.0)
	if age<=0: return
	var pieces := 1 if full else (2 if power>1.1 or cross else 4)
	for n in pieces:
		var a := fposmod(cell*.754878+j*.343+n*.3571,.999)
		var b := fposmod(cell*.56984+n*.638+gem*.176,1.0)
		var t := age/(.24+.15*b)
		if t>=1.0: continue
		var direction := v.rotated((a-.5)*2.25) if v!=Vector2.ZERO else Vector2.from_angle(a*TAU)
		var s := 1.0-pow(1.0-t,2.3)
		var at := p+direction*(5+(24+27*b)*s)+Vector2(0,36*t*t-23*t)
		if not canvas.BOARD.grow(-10).has_point(at): continue
		var u := 1.0-smoothstep(.31,1.0,t)
		var light := 1.05+.58*(1.0-t)
		var from := Rect2(19+floori(a*24),20+floori(b*22),16,12)
		var scale := u*(.55+.57*b)
		canvas.draw_set_transform(canvas.offset+at.round(),a*6.28+t*(5+4*b),Vector2.ONE*scale)
		canvas.draw_texture_rect_region(canvas.gems[gem%6],Rect2(-4,-3,8,6),from,Color(light,light,light,u))
		canvas.draw_rect(Rect2(-4,-3,7,1.5),Color(LIGHT,u*.9))
		canvas.draw_set_transform(canvas.offset)

func paint(canvas, t: float) -> void:
	if t<0 or t>=.55: return
	for p in sources:
		# 冲击波冲出火团，火心随后破开，碎焰最后散去。
		var idx := mini(23,floori(t*44))
		var side := 152*power
		_sprite(canvas,flame,128,idx,p,side,Color.WHITE)
		if t<.42:
			_sprite(canvas,ring,192,floori(t*35/.42),p,222*power,Color.WHITE)
		if cross and t<.26:
			for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
				for sign_: int in [-1,1]:
					var tip := axis*sign_*minf(380,t*1770)
					for strip: int in [-1,0,1]:
						var start := p+axis.orthogonal()*strip*CELL
						var trail := Rect2(start+tip*.45,tip*.55).abs().grow(1.5)
						var ray: Rect2 = trail.intersection(canvas.BOARD)
						if ray.has_area(): canvas.draw_rect(ray,Color(HOT,1-t/.26))
		for i in (24 if full else 15):
			var a := fposmod(i*.61803,.999)
			var u := (t-.02-a*.045)/(.33+.15*a)
			if u<=0 or u>=1: continue
			var d := Vector2.from_angle(TAU*(i*.38197+.013*cos(float(i))))
			var distance := (66+43*fposmod(i*.7838,1.0))*power
			var at := p+d*(18+distance*(1-pow(1-u,2.8)))+Vector2(0,37*u*u-8*u)
			if not canvas.BOARD.grow(-6).has_point(at): continue
			var tint := LIGHT.lerp(Color("ed4326"),u)
			tint.a = 1.0-smoothstep(.58,1.0,u)
			var side_px := 1+roundf(2.25*(1-u))
			canvas.draw_rect(Rect2(at.round(),Vector2.ONE*side_px),tint)
			if i%4==0 and u<.64: canvas._glint(at.round(),1,tint)
