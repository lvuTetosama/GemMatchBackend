extends RefCounted

# 用格和秒计算。首颗消失的时刻为零，同列上方的宝石稍后跟上。
const CLEAR_GAP := .072
const FOLLOW_GAP := .033
const MAX_SPREAD := .30
const FLIP_TIME := .22
const FIRST_GONE := FLIP_TIME*.74

const GRAVITY := 40.0
const MAX_SPEED := 11.5
const ACCEL_TIME := MAX_SPEED/GRAVITY
const ACCEL_DISTANCE := .5*GRAVITY*ACCEL_TIME*ACCEL_TIME

var wave_times := PackedFloat64Array()
var gap := 0.0
var duration := 0.0
var distance := PackedInt32Array()
var starts := PackedFloat64Array()

func vanish_time(order: int) -> float:
	return order*gap if wave_times.is_empty() else wave_times[order]

# 从静止放手。落差很大时限制最高速度，跨过中间格时继续原来的运动。
func _travel(t: float) -> float:
	if t<=0.0: return 0.0
	if t<ACCEL_TIME: return .5*GRAVITY*t*t
	return ACCEL_DISTANCE+MAX_SPEED*(t-ACCEL_TIME)

# 反算经过某个格子所需的时间，排好同一列的先后次序。
func _time_for(cells: int) -> float:
	if cells<=ACCEL_DISTANCE: return sqrt(2.0*cells/GRAVITY)
	return ACCEL_TIME+(cells-ACCEL_DISTANCE)/MAX_SPEED

func prepare(cleared: Array, created: Array = [], times := PackedFloat64Array()) -> void:
	wave_times = times
	gap = minf(CLEAR_GAP,MAX_SPREAD/maxi(1,cleared.size()-1))
	duration = 0.0
	distance.resize(64)
	starts.resize(64)
	var order := PackedInt32Array()
	order.resize(64)
	order.fill(-1)
	for j in cleared.size():
		# 本轮合成的特殊宝石仍占一格，可随下面的空位下落。
		if cleared[j] not in created: order[cleared[j]] = j
	for col in 8:
		var target := 7
		var last_landing := 0.0
		# 跳过消掉的格子，负行号是棋盘上方等待补入的宝石。
		for source in range(7,-9,-1):
			if target<0: break
			if source>=0 and order[source*8+col]>=0: continue
			var i := target*8+col
			var cells := target-source
			target -= 1
			distance[i] = cells
			starts[i] = 0.0
			if cells==0: continue
			var flight := _time_for(cells)
			# 到达第 k 个空位前它必须已经空出。只推迟起点，途中不刹车。
			var k := 0
			for row in range(maxi(0,source+1),8):
				var j := order[row*8+col]
				if j<0: continue
				starts[i] = maxf(starts[i],vanish_time(j)-_time_for(k))
				k += 1
			# 下方宝石先落稳。相同落差时，上方每颗晚 33 毫秒起落。
			starts[i] = maxf(starts[i],last_landing+FOLLOW_GAP-flight)
			last_landing = starts[i]+flight
		duration = maxf(duration,last_landing)
	duration += .014

func remaining(i: int, seconds: float) -> float:
	return maxf(0.0,distance[i]-_travel(seconds-starts[i]))
