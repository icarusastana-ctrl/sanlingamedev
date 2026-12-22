extends Node2D
## НЕОН-ГОНКИ. Студия игр SANLIN.
## Этап 3 из 7: дрифт, нитро и ускорители
## Вся игра в одном скрипте: всё рисуется и звучит из кода, картинки не нужны.
## Управление: стрелки или WASD — ехать, Пробел — дрифт, Shift — нитро.

# ===== Настройки: меняй числа и смотри, что получится =====
const GAME_TITLE := "НЕОН-ГОНКИ"               # название игры
const PLAYER_NAME := "Гонщик"                  # твой ник
const TRACK_WIDTH := 240.0                     # ширина трассы
const PADS := 4                                # сколько ускорителей на трассе
const MAX_SPEED := 820.0                       # самая большая скорость
const ACCEL := 520.0                           # как быстро разгоняется
const BRAKE := 950.0                           # как сильно тормозит
const TURN := 3.1                              # как быстро поворачивает
const GRIP := 7.0                              # сцепление с дорогой (меньше = больше заносит)
const DRIFT_GRIP := 1.2                        # сцепление, когда жмёшь дрифт
const NITRO_BOOST := 1.45                      # во сколько раз быстрее с нитро
# Цвета. Если число в цвете больше 1, этот цвет светится.
const CAR_COLOR := Color(1.7, 0.3, 1.3)        # машинка: розовый неон
const CAR_SIZE := 1.3                          # размер машинки
const EDGE_A := Color(0.2, 1.2, 1.9)           # один край трассы: голубой
const EDGE_B := Color(1.7, 0.3, 1.2)           # другой край: розовый
const PAD_COLOR := Color(0.3, 1.9, 1.0)        # ускорители: мятный
const SKID_COLOR := Color(0.75, 0.3, 1.5, 0.55) # следы от дрифта
const ROAD_COLOR := Color(0.12, 0.08, 0.2)     # асфальт
const NIGHT := Color(0.02, 0.01, 0.05)         # цвет ночи

# ===== Трасса и город =====
var curve := Curve2D.new()          # линия посередине трассы
var pts := PackedVector2Array()     # точки этой линии
var track_len := 0.0
var bounds := Rect2()
var houses: Array[Rect2] = []       # дома ночного города
var house_col := PackedColorArray()
var windows: Array[Rect2] = []      # горящие окна
var window_col := PackedColorArray()
var pads: Array[Transform2D] = []   # ускорители: где лежат и куда смотрят
var pads_node := Node2D.new()

# ===== Машинка и эффекты =====
var car := Node2D.new()
var cam := Camera2D.new()
var deco := Node2D.new()
var sparks: CPUParticles2D
var skids := Node2D.new()
var flame: CPUParticles2D
var smoke: CPUParticles2D
var skid_l: Line2D
var skid_r: Line2D
var vel := Vector2.ZERO
var speed := 0.0
var look := Vector2.ZERO
var shake := 0.0
var spark_wait := 0.0
var nitro := 1.0
var pad_time := 0.0                 # сколько ещё действует ускоритель
var fast := false                   # сейчас работает нитро или ускоритель

# ===== Экран с цифрами =====
var hud := CanvasLayer.new()
var speed_label: Label
var nitro_fill: ColorRect


func _ready() -> void:
	setup_keys()
	setup_glow()
	make_track()
	build_world()
	build_car()
	build_hud()


func _process(delta: float) -> void:
	drive(delta)
	effects(delta)
	update_hud()


# ---------- Кнопки ----------
func setup_keys() -> void:
	add_keys("gas", [KEY_UP, KEY_W])
	add_keys("brake", [KEY_DOWN, KEY_S])
	add_keys("left", [KEY_LEFT, KEY_A])
	add_keys("right", [KEY_RIGHT, KEY_D])
	add_keys("drift", [KEY_SPACE])
	add_keys("nitro", [KEY_SHIFT])


func add_keys(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


# ---------- Неоновое свечение ----------
func setup_glow() -> void:
	RenderingServer.set_default_clear_color(NIGHT)
	get_viewport().use_hdr_2d = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_strength = 1.1
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.75
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var levels := [0.0, 1.0, 1.0, 0.7, 0.3, 0.0, 0.0]
	for i in 7:
		env.set_glow_level(i, levels[i])
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


# ---------- Трасса ----------
func make_track() -> void:
	var raw: Array[Vector2] = []
	var n := 28
	for i in n:
		var a := TAU * i / n
		var r := 1.0 + 0.2 * sin(2.0 * a + 0.4) + 0.1 * cos(3.0 * a) + 0.06 * sin(5.0 * a + 1.3)
		raw.append(Vector2(cos(a) * 2000.0, sin(a) * 1250.0) * r)
	for i in n + 1:
		var tangent := (raw[(i + 1) % n] - raw[(i - 1 + n) % n]) / 6.0
		curve.add_point(raw[i % n], -tangent, tangent)
	curve.bake_interval = 16.0
	track_len = curve.get_baked_length()
	pts = curve.get_baked_points()
	if pts[0].distance_to(pts[pts.size() - 1]) < 1.0:
		pts.remove_at(pts.size() - 1)


func at(offset: float) -> Vector2:
	# точка на середине трассы; если offset больше длины круга, считаем новый круг
	return curve.sample_baked(fposmod(offset, track_len))


func build_world() -> void:
	bounds = Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bounds = bounds.expand(p)
	# ночной город: дома с горящими окнами вокруг трассы
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var palette := [Color(0.25, 1.1, 1.7), Color(1.6, 0.3, 1.2), Color(1.7, 1.2, 0.3), Color(0.8, 0.4, 1.7)]
	var cell := 260.0
	var area := bounds.grow(1100.0)
	for gx in range(floori(area.position.x / cell), ceili(area.end.x / cell)):
		for gy in range(floori(area.position.y / cell), ceili(area.end.y / cell)):
			var c := Vector2(gx + 0.5, gy + 0.5) * cell
			if c.distance_to(curve.get_closest_point(c)) < TRACK_WIDTH * 0.5 + cell * 0.8 or rng.randf() < 0.2:
				continue
			var size := Vector2(rng.randf_range(0.45, 0.8), rng.randf_range(0.45, 0.8)) * cell
			var house := Rect2(c - size / 2.0, size)
			var col: Color = palette[rng.randi() % palette.size()]
			houses.append(house)
			house_col.append(col)
			for wx in range(14, int(size.x) - 14, 22):
				for wy in range(14, int(size.y) - 14, 22):
					if rng.randf() < 0.3:
						windows.append(Rect2(house.position + Vector2(wx, wy), Vector2(9, 9)))
						window_col.append(col * rng.randf_range(0.35, 0.8))
	queue_redraw()
	# асфальт и два светящихся края
	var road := Line2D.new()
	road.points = pts
	road.closed = true
	road.width = TRACK_WIDTH
	road.default_color = ROAD_COLOR
	road.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(road)
	var side_a := PackedVector2Array()
	var side_b := PackedVector2Array()
	var m := pts.size()
	for i in m:
		var t := (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized()
		var nrm := Vector2(-t.y, t.x)
		side_a.append(pts[i] + nrm * TRACK_WIDTH * 0.5)
		side_b.append(pts[i] - nrm * TRACK_WIDTH * 0.5)
	add_child(neon_line(side_a, Color(EDGE_A * 0.5, 0.22), 30.0))
	add_child(neon_line(side_b, Color(EDGE_B * 0.5, 0.22), 30.0))
	add_child(neon_line(side_a, EDGE_A, 6.0))
	add_child(neon_line(side_b, EDGE_B, 6.0))
	add_child(deco)
	deco.draw.connect(draw_deco)
	place_pads()
	add_child(pads_node)
	pads_node.draw.connect(draw_pads)
	add_child(skids)


func neon_line(points: PackedVector2Array, color: Color, width: float) -> Line2D:
	var l := Line2D.new()
	l.points = points
	l.closed = true
	l.width = width
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.antialiased = true
	return l


func _draw() -> void:
	# улицы и дома ночного города
	var area := bounds.grow(1200.0)
	var grid := Color(0.45, 0.18, 0.85, 0.22)
	var width := 2.0
	var x := snappedf(area.position.x, 120.0)
	while x < area.end.x:
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), grid, width)
		x += 120.0
	var y := snappedf(area.position.y, 120.0)
	while y < area.end.y:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), grid, width)
		y += 120.0
	for i in houses.size():
		draw_rect(houses[i], Color(0.07, 0.04, 0.13))
		draw_rect(houses[i], Color(house_col[i] * 0.45, 0.8), false, 2.0)
	for i in windows.size():
		draw_rect(windows[i], window_col[i])


func draw_deco() -> void:
	# пунктир посередине трассы
	var m := pts.size()
	for i in range(0, m - 2, 6):
		deco.draw_line(pts[i], pts[i + 2], Color(1, 1, 1, 0.2), 4.0)
	# бордюры в поворотах
	for i in range(0, m, 2):
		var t1 := pts[(i + 12) % m] - pts[(i + 8) % m]
		var t0 := pts[(i - 8 + m) % m] - pts[(i - 12 + m) % m]
		if absf(t1.angle_to(t0)) < 0.3:
			continue
		var a := pts[i]
		var b := pts[(i + 2) % m]
		var na := (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized().orthogonal()
		var nb := (pts[(i + 3) % m] - pts[(i + 1) % m]).normalized().orthogonal()
		var white := int(i / 2.0) % 2 == 0
		for side in [1.0, -1.0]:
			var col: Color = Color(0.92, 0.92, 1.0) if white else (Color(0.2, 0.6, 1.0) if side > 0.0 else Color(0.95, 0.2, 0.6))
			var o1 := TRACK_WIDTH * 0.5 - 5.0
			var o2 := TRACK_WIDTH * 0.5 - 19.0
			deco.draw_colored_polygon(PackedVector2Array([a - na * side * o1, b - nb * side * o1, b - nb * side * o2, a - na * side * o2]), col)
	# линия старта в шашечку
	var t := (pts[1] - pts[0]).normalized()
	var nrm := Vector2(-t.y, t.x)
	var cell := TRACK_WIDTH / 10.0
	for row in 2:
		for k in 10:
			var c: Color = Color(1, 1, 1) if (k + row) % 2 == 0 else Color(0.06, 0.03, 0.12)
			var center := pts[0] + nrm * cell * (k - 4.5) + t * cell * (row + 0.5)
			var hx := t * cell * 0.5
			var hy := nrm * cell * 0.5
			deco.draw_colored_polygon(PackedVector2Array([center - hx - hy, center + hx - hy, center + hx + hy, center - hx + hy]), c)


# ---------- Ускорители ----------
func place_pads() -> void:
	# в каждой части трассы ищем самое прямое место
	for k in PADS:
		var best := 0.0
		var best_bend := 99.0
		for j in 12:
			var o := track_len * (k + 0.15 + j * 0.06) / PADS
			var bend := absf((at(o + 250.0) - at(o)).angle_to(at(o) - at(o - 250.0)))
			if bend < best_bend:
				best_bend = bend
				best = o
		var dir := (at(best + 20.0) - at(best - 20.0)).normalized()
		var lane := TRACK_WIDTH * 0.22 * (1.0 if k % 2 == 0 else -1.0)
		pads.append(Transform2D(dir.angle(), at(best) + dir.orthogonal() * lane))


func draw_pads() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for pad: Transform2D in pads:
		pads_node.draw_set_transform_matrix(pad)
		pads_node.draw_rect(Rect2(-60, -42, 120, 84), Color(PAD_COLOR * 0.35, 0.3))
		for i in 3:
			var x := -38.0 + i * 28.0
			var glow := 0.7 + 0.5 * sin(t * 10.0 - i * 1.5)  # стрелки мигают по очереди
			pads_node.draw_polyline(PackedVector2Array([Vector2(x, -26), Vector2(x + 20, 0), Vector2(x, 26)]), Color(PAD_COLOR * glow, 1.0), 7.0, true)


func check_pads(fwd: Vector2) -> void:
	for pad: Transform2D in pads:
		var local := pad.affine_inverse() * car.position
		if absf(local.x) < 60.0 and absf(local.y) < 52.0 and pad_time < 0.5:
			pad_time = 0.9
			vel += fwd * 260.0
			shake = minf(shake + 5.0, 16.0)


# ---------- Машинка ----------
func build_car() -> void:
	add_child(car)
	car.draw.connect(draw_car.bind(car, CAR_COLOR))
	smoke = make_particles(Color(0.7, 0.5, 1.0, 0.3), Color(0.4, 0.2, 0.8, 0.0), 40)
	smoke.position = Vector2(-24, 0) * CAR_SIZE
	smoke.spread = 50.0
	smoke.initial_velocity_min = 30.0
	smoke.initial_velocity_max = 80.0
	smoke.scale_amount_min = 8.0
	smoke.scale_amount_max = 16.0
	smoke.lifetime = 0.8
	smoke.show_behind_parent = true
	car.add_child(smoke)
	flame = make_particles(Color(2.0, 0.9, 0.25), Color(1.6, 0.2, 1.2, 0.0), 70)
	flame.position = Vector2(-36, 0) * CAR_SIZE
	flame.show_behind_parent = true
	car.add_child(flame)
	sparks = make_particles(Color(2.0, 1.7, 0.8), Color(1.6, 0.4, 0.2, 0.0), 30)
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.spread = 180.0
	sparks.initial_velocity_min = 200.0
	sparks.initial_velocity_max = 420.0
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 4.0
	sparks.z_index = 2
	add_child(sparks)
	car.add_child(cam)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.make_current()
	# машинка встаёт на линию старта
	car.position = pts[0]
	car.rotation = (pts[1] - pts[0]).angle()


func make_particles(from: Color, to: Color, amount: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 0.45
	p.emitting = false
	p.local_coords = false
	p.direction = Vector2.LEFT
	p.spread = 16.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 180.0
	p.initial_velocity_max = 340.0
	p.damping_min = 60.0
	p.damping_max = 140.0
	p.scale_amount_min = 4.0
	p.scale_amount_max = 8.0
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	p.color_ramp = g
	return p


func draw_car(c: Node2D, color: Color) -> void:
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2(CAR_SIZE, CAR_SIZE))
	c.draw_circle(Vector2.ZERO, 44.0, Color(color * 0.45, 0.16))  # подсветка снизу
	var beam := Color(1.0, 0.95, 0.75, 0.16)
	c.draw_polygon(PackedVector2Array([Vector2(34, -9), Vector2(190, -62), Vector2(190, 62), Vector2(34, 9)]), PackedColorArray([beam, Color(beam, 0.0), Color(beam, 0.0), beam]))  # свет фар
	for w: Vector2 in [Vector2(20, -16), Vector2(20, 16), Vector2(-18, -16), Vector2(-18, 16)]:
		c.draw_rect(Rect2(w - Vector2(8, 3.5), Vector2(16, 7)), Color(0.15, 0.12, 0.25))  # колёса
	var body := PackedVector2Array([Vector2(37, 0), Vector2(33, -10), Vector2(22, -15), Vector2(-20, -16), Vector2(-31, -13), Vector2(-34, 0), Vector2(-31, 13), Vector2(-20, 16), Vector2(22, 15), Vector2(33, 10)])
	c.draw_colored_polygon(body, Color(0.12, 0.05, 0.2))
	var edge := body.duplicate()
	edge.append(body[0])
	c.draw_polyline(edge, color, 3.0, true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(13, -10), Vector2(-8, -11), Vector2(-13, 0), Vector2(-8, 11), Vector2(13, 10)]), Color(0.3, 1.0, 1.4, 0.6))  # стекло
	c.draw_line(Vector2(-31, -14), Vector2(-31, 14), color, 4.0)  # спойлер
	c.draw_circle(Vector2(33, -6), 3.2, Color(1.8, 1.8, 1.5))  # фары
	c.draw_circle(Vector2(33, 6), 3.2, Color(1.8, 1.8, 1.5))
	c.draw_rect(Rect2(-35, -12, 3, 6), Color(1.8, 0.15, 0.25))  # задние огни
	c.draw_rect(Rect2(-35, 6, 3, 6), Color(1.8, 0.15, 0.25))


func drive(delta: float) -> void:
	var gas := Input.get_action_strength("gas") - Input.get_action_strength("brake")
	var steer := Input.get_action_strength("right") - Input.get_action_strength("left")
	var drifting := Input.is_action_pressed("drift")
	var boost := Input.is_action_pressed("nitro") and nitro > 0.0 and gas > 0.0
	if pad_time > 0.0:
		pad_time -= delta
	fast = boost or pad_time > 0.0
	# руль: чем быстрее едешь, тем лучше машинка слушается
	var fwd := Vector2.RIGHT.rotated(car.rotation)
	var f := vel.dot(fwd)
	var steer_power := clampf(absf(f) / 250.0, 0.0, 1.0) * signf(f)
	car.rotation += steer * TURN * steer_power * delta * (1.35 if drifting else 1.0)
	# скорость вперёд (f) и вбок (s)
	fwd = Vector2.RIGHT.rotated(car.rotation)
	var side := Vector2(-fwd.y, fwd.x)
	f = vel.dot(fwd)
	var s := vel.dot(side)
	var top := MAX_SPEED * (NITRO_BOOST if fast else 1.0)
	if gas > 0.0:
		f = move_toward(f, top, ACCEL * (2.5 if fast else 1.0) * gas * delta)
	elif gas < 0.0:
		f = move_toward(f, -MAX_SPEED * 0.35, (BRAKE if f > 0.0 else ACCEL * 0.6) * -gas * delta)
	else:
		f = move_toward(f, 0.0, 200.0 * delta)
	if drifting:
		f = move_toward(f, 0.0, 140.0 * delta)
	s = lerpf(s, 0.0, clampf((DRIFT_GRIP if drifting else GRIP) * delta, 0.0, 1.0))
	vel = fwd * f + side * s
	car.position += vel * delta
	speed = absf(f)
	# нитро тратится, а потом само копится
	if boost:
		nitro = maxf(nitro - delta * 0.5, 0.0)
	else:
		nitro = minf(nitro + delta * 0.12, 1.0)
	flame.emitting = fast
	var sliding := absf(s) > 120.0 and speed > 150.0
	smoke.emitting = sliding
	hit_walls(delta)
	check_pads(fwd)
	skid_marks(sliding, fwd, side)


func hit_walls(delta: float) -> void:
	spark_wait -= delta
	var center := curve.get_closest_point(car.position)
	var away := car.position - center
	var limit := TRACK_WIDTH * 0.5 - 18.0 * CAR_SIZE
	if away.length() <= limit:
		return
	var n := away.normalized()
	car.position = center + n * limit
	var push := vel.dot(n)
	if push > 0.0:
		vel -= n * push * 1.4  # отскок от неонового бортика
		vel *= 0.97
		if push > 140.0 and spark_wait <= 0.0:
			spark_wait = 0.15
			crash(car.position + n * 20.0 * CAR_SIZE, push)


func crash(pos: Vector2, power: float) -> void:
	# удар: искры, тряска камеры
	shake = minf(shake + power * 0.025, 16.0)
	sparks.global_position = pos
	sparks.restart()


func skid_marks(on: bool, fwd: Vector2, side: Vector2) -> void:
	if not is_instance_valid(skid_l) or not is_instance_valid(skid_r):
		skid_l = null
		skid_r = null
	if not on:
		skid_l = null
		skid_r = null
		return
	if skid_l == null:
		skid_l = new_skid()
		skid_r = new_skid()
	var back := car.position - fwd * 20.0 * CAR_SIZE
	var n := skid_l.get_point_count()
	var wheel := side * 16.0 * CAR_SIZE
	if n == 0 or skid_l.get_point_position(n - 1).distance_to(back + wheel) > 8.0:
		skid_l.add_point(back + wheel)
		skid_r.add_point(back - wheel)


func new_skid() -> Line2D:
	var l := Line2D.new()
	l.width = 6.0
	l.default_color = SKID_COLOR
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	skids.add_child(l)
	if skids.get_child_count() > 60:
		skids.get_child(0).queue_free()
	return l


# ---------- Камера и эффекты ----------
func effects(delta: float) -> void:
	shake = move_toward(shake, 0.0, 40.0 * delta)
	look = look.lerp(vel * 0.22, clampf(delta * 3.0, 0.0, 1.0))
	cam.offset = look + Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	var z := lerpf(0.9, 0.7, clampf(speed / MAX_SPEED, 0.0, 1.0))
	cam.zoom = cam.zoom.lerp(Vector2(z, z), clampf(delta * 2.0, 0.0, 1.0))
	for l in skids.get_children():
		var line := l as Line2D
		line.modulate.a -= delta * 0.07
		if line.modulate.a <= 0.0:
			line.queue_free()
	pads_node.queue_redraw()  # стрелки ускорителей мигают


# ---------- Экран с цифрами ----------
func build_hud() -> void:
	add_child(hud)
	speed_label = add_label(40, Color(1.0, 0.55, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP)
	var title := add_label(18, Color(0.85, 0.8, 1.0, 0.6), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
	title.text = GAME_TITLE + "  ·  автор: " + PLAYER_NAME
	var hint := add_label(17, Color(0.85, 0.8, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM)
	hint.text = "Стрелки — ехать    Пробел — дрифт    Shift — нитро"
	var nitro_label := add_label(18, Color(1.0, 0.75, 0.35), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_BOTTOM)
	nitro_label.text = "НИТРО"
	nitro_label.offset_bottom = -40.0
	var bar := ColorRect.new()
	bar.color = Color(0.1, 0.05, 0.2, 0.8)
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 26.0
	bar.offset_right = 246.0
	bar.offset_top = -38.0
	bar.offset_bottom = -22.0
	hud.add_child(bar)
	nitro_fill = ColorRect.new()
	nitro_fill.color = Color(1.0, 0.6, 0.2)
	nitro_fill.size = Vector2(220, 16)
	bar.add_child(nitro_fill)


func add_label(size: int, color: Color, h: HorizontalAlignment, v: VerticalAlignment) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 26.0
	l.offset_top = 16.0
	l.offset_right = -26.0
	l.offset_bottom = -16.0
	l.horizontal_alignment = h
	l.vertical_alignment = v
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.0, 0.14))
	l.add_theme_constant_override("outline_size", maxi(4, int(size / 6.0)))
	hud.add_child(l)
	return l


func update_hud() -> void:
	speed_label.text = "%d км/ч" % int(speed * 0.3)
	nitro_fill.size.x = 220.0 * nitro
