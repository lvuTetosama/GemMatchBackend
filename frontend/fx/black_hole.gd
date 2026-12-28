extends RefCounted

# 箭头只负责视觉。消除格、合成格和得分都来自后端的当前轮次。
const Art := preload("res://fx/special_gems.gd")
const STEP := 46.0
const MAX_PULL := 5.0 * STEP
const RIM_WIDTHS := [6.0, 3.0, 1.0, -1.0]

class Hole:
	var center: Vector2
	var vertical: bool
	var colors: Array[Color] = []

	func distance_to(pos: Vector2) -> float:
		var delta := (pos - center).abs()
		var off_axis := delta.x if vertical else delta.y
		if off_axis > 0.5: return INF
		return delta.y if vertical else delta.x

var sources: Array[Hole] = []
var owners := PackedInt32Array()
var delays := PackedFloat64Array()

# 绘制期间使用沿箭头方向的局部坐标。纵向只需交换两条轴。
var host
var vertical := false
var origin := Vector2.ZERO
var ink: Array[Color] = []
var near_end := 0.0
var far_end := 0.0

func active() -> bool:
	return not sources.is_empty()

func reset() -> void:
	sources.clear()
	owners.clear()
	delays.clear()

func prepare(canvas, cells: Array, triggers: Array) -> void:
	reset()
	for cell in triggers:
		var id: int = canvas.board[cell]
		var kind := floori(id / 6.0)
		if kind != 1 and kind != 2: continue
		var hole := Hole.new()
		hole.center = canvas._center(cell)
		hole.vertical = kind == 2
		for value in Art.ARROW_COLORS[canvas.NAMES[id % 6]]:
			hole.colors.append(Color(value))
		sources.append(hole)
	if not active(): return

	# 交叉点只被吸走一次，优先给更近的黑洞。最远两格也会在收束前抵达。
	for j in cells.size():
		var at: Vector2 = canvas._center(cells[j])
		var owner := -1
		var distance := INF
		for i in sources.size():
			var d := sources[i].distance_to(at)
			if d < distance:
				distance = d
				owner = i
		owners.append(owner)
		delays.append(minf(distance, MAX_PULL) * .00064 if owner >= 0 else minf(.082, .018*j))

func _bind(canvas, hole: Hole) -> void:
	host = canvas
	origin = hole.center
	vertical = hole.vertical
	ink = hole.colors
	near_end = origin.y - canvas.BOARD.position.y if vertical else origin.x - canvas.BOARD.position.x
	far_end = (canvas.BOARD.size.y if vertical else canvas.BOARD.size.x) - near_end

func swallow(canvas, j: int, gem: int, pos: Vector2, age: float) -> void:
	if age > .23: return
	if age <= 0.0:
		canvas._pose(gem, pos-Vector2(0,2), Vector2.ONE*1.065, 0., .17, 3.)
		return
	var owner := owners[j]
	if owner < 0:
		# 与箭头同时三消、但不在光带上的宝石留在原位缩小。
		var z := 1.0 - smoothstep(0.0, .124, age)
		if z > .01: canvas._pose(gem, pos-Vector2(0,2*z), Vector2.ONE*(z*1.065), 0., .17+.32*sin(PI*z))
		return
	_bind(canvas, sources[owner])
	var distance := pos.y - origin.y if vertical else pos.x - origin.x
	_pull(gem, pos, distance, age)
	host = null

func paint(canvas, t: float) -> void:
	if not active() or t < -.16 or t > .63: return
	var dim := .19 * _u(-.16, .0, t) * _keep(t, .16, .45) * 1.52
	host = canvas
	if dim > .001: host.draw_rect(host.BOARD, Color(.033,.018,.088,dim))
	for hole in sources:
		_bind(canvas, hole)
		if t < 0.0:
			var f := _u(-.16, 0., t)
			for s: float in [-1., 1.]:
				var x := s*(16.+24.*(1.-f))
				_strip(x,x+s*9.*f,0.,1.75,5,f)
				_strip(x,x+s*5.*f,0.,3.3,4,.54*f)
		_eclipse(t)
	host = null

func _u(lo:float,hi:float,t:float)->float:
	return smoothstep(lo,hi,t)

func _noise(k:int) -> float:
	return fposmod(sin(9.733*k+2.918)*27618.5446,1.0)

func _b(x:float,y:float,w:float,h:float,k:int,a:float=1.0) -> void:
	if a<.025 or w<=.0 or h<=.0: return
	var pos:=Vector2(x,y)
	var sz:=Vector2(w,h)
	if vertical:
		pos=Vector2(y,x)
		sz=Vector2(h,w)
	var r:=Rect2((origin+pos).round(),sz.round().max(Vector2.ONE)).intersection(host.BOARD)
	if r.has_area(): host.draw_rect(r,Color(ink[k],minf(a,1.0)))

func _strip(x1:float,x2:float,y:float,h:float,k:int,a:float=1.0) -> void:
	_b(minf(x1,x2),y-h*.5,absf(x2-x1),h,k,a)

func _raster(x0:float,y0:float,x1:float,y1:float,width:float,k:int,a:float=1.0,unit:float=2.0) -> void:
	if a<.025: return
	var dx:=x1-x0
	var dy:=y1-y0
	var n:=maxi(1,ceili(maxf(absf(dx),absf(dy))/unit))
	for i in n:
		var f:=(i+.5)/n
		_b(x0+dx*f-width*.5,y0+dy*f-width*.5,width,width,k,a)

# 四尖星保留断开的像素亮点，不用连续的模糊晕。
func _star(x:float,y:float,r:float,a:float,stretch:float=1.0) -> void:
	if a<.03 or r<.7: return
	var h:=r*stretch
	_b(x-r,y-1,r*2,2,4,.76*a)
	_b(x-1,y-h,2,h*2,4,.76*a)
	_b(x-r*.68,y-.55,r*1.36,1,6,a)
	_b(x-.55,y-h*.68,1,h*1.36,6,a)
	_b(x-r*.32,y-h*.12,r*.64,h*.24,5,a)
	_b(x-r*.12,y-h*.32,r*.24,h*.64,5,a)
	var s:=maxf(1.0,r*.29)
	_b(x-.5*s,y-.5*s,s,s,6,a)

func _dir(x:float,y:float)->Vector2:
	return Vector2(y,x) if vertical else Vector2(x,y)

func _seed(x:float)->int:
	return roundi(x/STEP)*79+177

func _keep(t:float,lo:float,hi:float)->float:
	return 1.-_u(lo,hi,t)

# 同步绘制原图上的切片，格子坐标均在 40 格画布上。
func _piece(id:int,pos:Vector2,xy:Vector2,wh:Vector2,scale_:Vector2,ang:float,light:Color,trim:float=0.)->void:
	if minf(scale_.x,scale_.y)<.016 or light.a<.015: return
	var uv:=Rect2(xy*2.,wh*2.)
	var rect:=Rect2(-.5*wh,wh)
	if trim>.0 and not host.BOARD.grow(-trim).has_point(pos):
		return
	host.draw_set_transform(host.offset+pos,ang,scale_)
	host.draw_texture_rect_region(host.gems[id],rect,uv,light)
	host.draw_set_transform(host.offset)

func _chip(gem:int,pos:Vector2,n:int,turn:float,s:float,a:float)->void:
	if s<.05 or a<.03 or not host.BOARD.grow(-5).has_point(pos):return
	var wh:=Vector2(5+2*_noise(n),4+_noise(n+1))
	var uv:=Vector2(11+12*_noise(n+733),11+10*_noise(n+373))
	var v:=1.+.58*a
	_piece(gem%6,pos,uv,wh,Vector2.ONE*s,turn,Color(v,v,v,a))

# 保留原宝石贴图。加速吸入时压窄切面，拖影和碎片沿同一条弧线收束。
func _pull(gem:int,pos:Vector2,d:float,t:float)->void:
	var s:=1. if d>=0 else -1.
	var dur:=.124+.00032*minf(absf(d),MAX_PULL)
	var f:=clampf(t/dur,.0,1.)
	var a:=_keep(f,.65,1.)
	var z:=1.065*pow(1.-f,1.16)
	var h:=pow(f,1.76)
	var x:=d*(1.-h)
	var arc:=minf(17.,absf(d)*.19)
	# 靠边的箭头压低弧线，以免宝石越出棋盘。
	if not host.BOARD.grow(-STEP).has_point(origin): arc=minf(arc,9.)
	var y:=-s*sin(PI*h)*arc
	var at:=origin+_dir(x,y)-Vector2(0.,2.*z)
	if f>.98:return
	var scale_:=_dir(z*(1.+2.35*f),z*(1.-.59*f))
	var turn:=s*f*(.23+.07*sin(d))
	var light:=1.17+.9*f
	var chip:Vector2
	for i in range(3,0,-1):
		chip=at+_dir(s*float(i)*9*f,-.14*i*y)
		_piece(gem,chip,Vector2.ZERO,Vector2.ONE*40,scale_*(1.-.1*i),turn,Color(ink[4],.21*(1.-.18*i)*_u(.01,.3,f)*a),14)
	if z>.01:_piece(gem,at,Vector2.ZERO,Vector2.ONE*40,scale_,turn,Color(light,light,light,a))
	if absf(d)>2.:
		for j in 3:
			var lag:=_noise(j*14+_seed(d))*.18
			var u:=clampf(f-lag,0.,1.)
			var point:=pos+_dir(-d*u*u,y+(j-1)*13.*sin(PI*u))
			_chip(gem,point,j+_seed(d),u*4.,.9*(1.-u),sin(PI*f))

# 两层弧线分布在黑洞的前后，光带与核心分开绘制。
func _orbit(rx:float,ry:float,slant:float,p:float,q:float,w:float,col:int,alpha:float)->void:
	if alpha<.025 or rx<1.:return
	var n:=maxi(4,ceili((q-p)*maxf(rx,ry)/1.6))
	for i in n:
		var u:=float(i)/n
		var theta:=lerpf(p,q,u)
		var x:=rx*cos(theta)
		var y:=ry*sin(theta)+x*slant
		var size:=maxf(1.,w*(.23+.77*sin(u*PI)))
		_b(x-.5*size,y-.5*size,size,size,col,alpha)

func _core(r:float,a:float,tilt:float)->void:
	if r<=1.0:return
	for i in range(-ceili(r+6),ceili(r+6)+1):
		var y:=float(i)
		for j in 4:
			var width:float=r+RIM_WIDTHS[j]
			if absf(y)>=width:continue
			var h:=sqrt(width*width-y*y)
			match j:
				0:_strip(-h,h,y,1,2,.39*a)
				1:_strip(-h,h,y,1,3,.97*a)
				2:_strip(-h,h,y,1,5,a)
				3:_strip(-h,h,y,1,0,a)
	_orbit(1.22*r,1.18*r,0.,PI+.18,TAU-.38,2.2,4,a)
	_orbit(.997*r,.997*r,0.,PI+.33,TAU-.08,2.7,6,a)
	_orbit(.84*r,.84*r,0.,PI+.95,TAU,1.85,2,.8*a)
	_orbit(.96*r,.96*r,0.,.15,PI*.67,2.4,5,.9*a)
	for j in range(-ceili(3.*r),ceili(3.*r)+1):
		var x:=float(j)
		var f:=x/(3*r)
		var near:=sqrt(maxf(.0,1.-f*f))
		var y:=x*tilt+(.12*r+.19*r*near)*near
		var w:=.1*r*(1.-f*f)
		_b(x,y-w*2,1,4*w,3,.73*a)
		_b(x,y-w,1,2*w,5,a)
		_b(x,y-.54*w,1,w,6,a)

func _pupil(r:float,a:float,tilt:float,t:float)->void:
	if r<=1.0:return
	_core(r,a,tilt)
	for j in 5:
		var v:=fposmod(j*.87+t*2.3,1.)*TAU
		if v>PI: continue
		_orbit(2.75*r,.49*r,tilt,v,v+1.,2,4,a*.87)

# 先吸入，再收束。余光在补位期间消散。
func _eclipse(t:float)->void:
	if t>.61:return
	var in_:=_u(-.075,.068,t)
	var a:=_keep(t,.298,.412)
	var tilt:=.16-.42*_u(-.11,.34,t)
	var radius:=(20.+4.*sin(PI*_u(.08,.34,t)))*in_*a
	if a>.015 and in_>.01:
		for s:float in [-1.,1.]:
			var end:=near_end if s<0 else far_end
			var d:=end*_u(-.06,.084,t)*_keep(t,.168,.355)
			var distance:=minf(d,end)
			var tail:=radius*.3
			var p:=a*in_
			for i in range(0,ceili(distance),2):
				var x:=float(i)
				var k:=1.-x/distance
				var y:=s*x*tilt*k
				var w:=tail*k*k+.75
				_strip(s*x,s*(x+2),y,4.*w,1,.74*p)
				_strip(s*x,s*(x+2),y,2.*w,3,.82*p)
				_strip(s*x,s*(x+2),y,w,5,k*p)
			for j in 19:
				var seed_:int=j*101+int(s*53.)
				var q:=fposmod(_noise(seed_)+t*(2.9+1.3*_noise(seed_+253)),1.)
				var l:=distance*(1.-pow(q,1.48))
				var h:=(1. if j%3 else -1.)*(2.+22.*_noise(seed_+213))
				var y:=s*(h*sin(q*PI)+l*tilt*q)
				var k:=p*sin(PI*q)
				var n:=minf(l,3.+_noise(seed_+8)*25.*q)
				if j%5==1:_star(s*l,y,3.5,k)
				else:_raster(s*l,y,s*(l-n),y*.88,1.5 if j%2 else 2.,3+j%3,k,1.1)
		for j in range(5):
			var f:=fposmod(t*2.6+j*.242,1.)
			var p:=PI+.28+f*2.
			_orbit(radius*(1.26+.99*f),radius*(1.13+.23*f),tilt,p,p+2.,2.,3+j%2,a*.75)
		_pupil(radius,a,tilt,t)
	if t>.349:
		var dt:=t-.349
		var f:=_u(.0,.184,dt)
		var b:=_u(0.,.031,dt)*_keep(dt,.037,.17)
		var r:=4.+34.*sqrt(f)
		_orbit(r,r*.8,0.,0.,TAU,3.-f*2,4,b*.7)
		_star(0.,0.,27*b,b,.75)
		for s:float in [-1.,1.]:
			_strip(0.,s*(12.+99*f),0.,2.,5,b)
			_flick(0.,dt,s,12,37.,57+int(s))

func _flick(x:float,age:float,s:float,n:int,r:float,seed_:int)->void:
	if age<0. or age>.28:return
	for j in n:
		var u:=seed_+37*j
		var f:=age/(.15+.124*_noise(u))
		if f>=1.:continue
		var a:=_keep(f,.27,1.)
		var m:=1.-pow(1.-f,2.45)
		var y:=(1. if j%2 else -1.)*r*(.16+.92*_noise(u+9))*m
		var at:=x+s*r*m*(.21+.76*_noise(u+67))
		if j%6==0:_star(at,y,3.6*a,a)
		else:_raster(at,y,lerpf(at,x,.27*a),y*(1.-.31*a),2.2*a+.6,3+j%3,a,1.)
