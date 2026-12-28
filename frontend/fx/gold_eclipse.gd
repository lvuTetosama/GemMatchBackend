extends "res://fx/black_hole.gd"

# 全消只画一个中心。宝石和格线由引力透镜拉伸，外围保持干净。
# t 从 PERFECT 七个字母跳完后开始，始终使用游戏时钟，倍速切换不重置。
const DURATION := 1.22
const COLLAPSE := .88
const PEAK := 1.01
const GOLD: Array[Color] = [
	Color("060508"), Color("4c260e"), Color("a65a17"), Color("dd9225"),
	Color("f1b83f"), Color("ffd879"), Color("fff0b9")
]

func _init() -> void:
	ink = GOLD
	delays.resize(64)
	delays.fill(0.0)

# 内圈先走，外圈随后卷入。半径越小，转动越快。
func _trajectory(start: Vector2, f: float) -> Vector2:
	var q := pow(f, 1.85)
	return start.rotated(-q*(1.06+1.44*q))*(1.0-q)

func _gem(index: int, id: int, t: float) -> void:
	var pos: Vector2 = host._center(index)
	var start := pos-origin
	var band := clampf((start.length()-32.5)/195.3, 0.0, 1.0)
	var seed := 71*index+19
	var lag := .025+.17*band+.043*_noise(seed)
	var life := .42+.31*band+.035*_noise(seed+31)
	var f := clampf((t-lag)/life, 0.0, 1.0)
	if f >= 1.0: return
	if f <= 0.0:
		host._pose(id, pos-Vector2(0,2), Vector2.ONE*1.065, 0.0, .17, 3.)
		return
	var path := _trajectory(start,f)
	var k := pow(f,1.5)
	var scale_ := 1.065*(1.-.82*k)
	var turn := -k*(1.75+.54*_noise(seed+115))
	var at := origin+path-Vector2(0.,2.*(1.-f))
	var light := .17+.32*k
	host._pose(id,at,Vector2(scale_,scale_*(1.-.18*k)),turn,light,3.*(1.-f))

# 全消的细弧每隔不到一个逻辑像素采样。弧线末端淡出，闭合波纹等宽。
func _orbit(rx:float,ry:float,slant:float,p:float,q:float,w:float,col:int,alpha:float)->void:
	if alpha<.025 or rx<1.: return
	var closed := is_equal_approx(q-p,TAU)
	var n := maxi(5,ceili((q-p)*maxf(rx,ry)*1.42))
	var prev := Vector2.INF
	for i in n:
		var u := float(i)/n
		var theta := lerpf(p,q,u)
		var x := rx*cos(theta)
		var y := ry*sin(theta)+x*slant
		var coverage := 1. if closed else smoothstep(0.,.45,sin(u*PI))
		var size := 1. if closed else maxf(1.,roundf(w*.80*coverage))
		var corner := (Vector2(x,y)-Vector2.ONE*(.5*size)).round()
		if corner==prev: continue
		prev=corner
		_b(corner.x,corner.y,size,size,col,alpha*coverage)

func _finish(t: float) -> void:
	var age := t-PEAK+.043
	if age<=0.: return
	var pulse := _u(0.,.045,age)*_keep(age,.046,.18)
	var progress_ := clampf(age/.242,0.,1.)
	var r := 9.+86.*(1.-pow(1.-progress_,2.3))
	var fade := _u(0.,.046,age)*_keep(age,.059,.24)
	_orbit(r,r,0.,0.,TAU,1.,4,fade*.84)
	_star(0.,0.,36.*pulse,pulse,.89)

func draw_field(canvas, gems: PackedInt32Array, t: float) -> void:
	host=canvas
	origin=canvas.BOARD.get_center()
	for cell in gems.size():
		_gem(cell,gems[cell],t)
	var shade := (.31+.15*_u(0.,.28,t))*_keep(t,.93,DURATION)
	host.draw_rect(host.BOARD,Color(.037,.033,.054,shade))
	host=null

# 透镜与吸积盘共享同一个半径。外侧旋臂约为黑核半径的四倍。
func core_radius(t: float) -> float:
	var open := 1.-pow(1.-clampf(t/.33,0.,1.),2.2)
	return (31.+5.*sin(PI*_u(.22,.92,t)))*open*_keep(t,COLLAPSE,PEAK)

func draw_clear(canvas, t: float) -> void:
	host=canvas
	origin=canvas.BOARD.get_center()
	# 黑核与金色旋臂已由棋盘视口绘制。这里仅处理闭合后的波纹。
	_finish(t)
	host=null
