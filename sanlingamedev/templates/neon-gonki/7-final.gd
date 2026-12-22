extends Node2D
## НЕОН-ГОНКИ. Студия игр SANLIN.
## Этап 7 из 7: заставка, игра готова!
## Вся игра в одном скрипте: всё рисуется и звучит из кода, картинки не нужны.
## Управление: Enter — старт, стрелки или WASD — ехать, Пробел — дрифт, Shift — нитро, R — заново, M — музыка, Esc — меню.

# ===== Настройки: меняй числа и смотри, что получится =====
const GAME_TITLE := "НЕОН-ГОНКИ"               # название игры
const PLAYER_NAME := "Гонщик"                  # твой ник
const LAPS := 3                                # сколько кругов в гонке
const RIVALS := 3                              # сколько соперников, от 0 до 4
const RIVAL_SPEED := 1.0                       # соперники: 0.8 — легче, 1.2 — сложнее
const TRACK_WIDTH := 240.0                     # ширина трассы
const PADS := 4                                # сколько ускорителей на трассе
const MAX_SPEED := 820.0                       # самая большая скорость
const ACCEL := 520.0                           # как быстро разгоняется
const BRAKE := 950.0                           # как сильно тормозит
const TURN := 3.1                              # как быстро поворачивает
const GRIP := 7.0                              # сцепление с дорогой (меньше = больше заносит)
const DRIFT_GRIP := 1.2                        # сцепление, когда жмёшь дрифт
const NITRO_BOOST := 1.45                      # во сколько раз быстрее с нитро
const VOLUME := 0.8                            # громкость, от 0 до 1
const MUSIC := true                            # музыка: true — играет, false — нет
# Цвета. Если число в цвете больше 1, этот цвет светится.
const CAR_COLOR := Color(1.7, 0.3, 1.3)        # машинка: розовый неон
const CAR_SIZE := 1.3                          # размер машинки
const EDGE_A := Color(0.2, 1.2, 1.9)           # один край трассы: голубой
const EDGE_B := Color(1.7, 0.3, 1.2)           # другой край: розовый
const PAD_COLOR := Color(0.3, 1.9, 1.0)        # ускорители: мятный
const SKID_COLOR := Color(0.75, 0.3, 1.5, 0.55) # следы от дрифта
const ROAD_COLOR := Color(0.12, 0.08, 0.2)     # асфальт
const NIGHT := Color(0.02, 0.01, 0.05)         # цвет ночи
const SAVE_FILE := "user://neon_gonki.cfg"     # здесь хранится рекорд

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
var throttle := 0.0                 # сколько жмёшь газ: для звука мотора

# ===== Соперники =====
class Rival:
	var node := Node2D.new()        # машинка соперника
	var name := ""
	var color := Color.WHITE
	var dist := 0.0                 # сколько проехал от старта
	var lane := 0.0                 # насколько левее или правее середины трассы
	var speed := 0.0
	var skill := 1.0                # насколько хорошо едет
	var wobble := 0.0               # чтобы немного вилял
	var done := false               # уже финишировал
	var time := 0.0                 # его время гонки

const RIVAL_NAMES := ["ВОЛЬТ", "БЛИЦ", "КОМЕТА", "ТАЙФУН"]
const RIVAL_SKILL := [0.97, 0.94, 0.91, 0.88]
const RIVAL_COLORS := [Color(0.2, 1.3, 1.9), Color(0.7, 1.9, 0.3), Color(1.9, 1.3, 0.25), Color(1.9, 0.25, 0.3), Color(0.8, 0.4, 1.9)]
var rivals: Array[Rival] = []
var clock := 0.0                    # время с начала гонки, общее для всех
var my_place := 1
var pass_wait := 0.0

# ===== Гонка =====
var state := "countdown"            # title (заставка), countdown (отсчёт), race (гонка) или finish (финиш)
var count := 3.0
var lap := 1
var lap_time := 0.0
var race_time := 0.0
var best_lap := 0.0
var passed_half := false
var last_off := 0.0

# ===== Экран с цифрами =====
var hud := CanvasLayer.new()
var speed_label: Label
var nitro_fill: ColorRect
var minimap := Control.new()
var lap_label: Label
var time_label: Label
var best_label: Label
var big_label: Label
var msg_label: Label
var end_label: RichTextLabel
var dim: ColorRect
var msg_time := 0.0
var big_time := 0.0
var place_label: Label

# ===== Звук и музыка =====
const RATE := 22050.0               # сколько чисел-громкостей в одной секунде звука
const BPM := 112.0                  # темп музыки: ударов в минуту
const CHORDS := [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]  # аккорды: ля-минор, фа, до, соль

class Sfx:
	var kind := "beep"              # beep — писк, noise — шум
	var hz := 440.0                 # высота звука
	var slide := 0.0                # как меняется высота: больше 0 — вверх
	var length := 0.2               # сколько секунд звучит
	var vol := 0.3                  # громкость
	var wait := 0.0                 # через сколько секунд начать
	var t := 0.0
	var phase := 0.0

var engine_sound: AudioStreamGeneratorPlayback
var fx_sound: AudioStreamGeneratorPlayback
var sounds: Array[Sfx] = []         # звуки, которые играют сейчас
var mix := PackedFloat32Array()
var music_on := MUSIC
var beep_n := 0
var eng_a := 0.0
var eng_b := 0.0
var eng_lp := 0.0
var song_t := 0.0
var m_step := -1
var m_bass := 0.0
var m_arp := 0.0
var m_bass_hz := 0.0
var m_arp_hz := 0.0

# ===== Заставка =====
var title_layer := CanvasLayer.new()
var title_best: Label
var start_label: Label
var fireworks: CPUParticles2D
var demo_dist := 0.0
var blink := 0.0


func _ready() -> void:
	setup_keys()
	setup_glow()
	make_track()
	build_world()
	build_car()
	build_rivals()
	build_hud()
	build_title()
	setup_sound()
	load_record()
	reset_race()
	show_title()


func _process(delta: float) -> void:
	match state:
		"title":
			demo(delta)
		"countdown":
			countdown(delta)
		_:
			if state == "race":
				race_time += delta
				lap_time += delta
			clock += delta
			drive(delta)
			move_rivals(delta)
	effects(delta)
	update_hud(delta)
	sound()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		reset_race()
	elif event.is_action_pressed("menu"):
		show_title()
	elif event.is_action_pressed("music"):
		music_on = not music_on


# ---------- Кнопки ----------
func setup_keys() -> void:
	add_keys("gas", [KEY_UP, KEY_W])
	add_keys("brake", [KEY_DOWN, KEY_S])
	add_keys("left", [KEY_LEFT, KEY_A])
	add_keys("right", [KEY_RIGHT, KEY_D])
	add_keys("drift", [KEY_SPACE])
	add_keys("nitro", [KEY_SHIFT])
	add_keys("restart", [KEY_R, KEY_ENTER, KEY_KP_ENTER])
	add_keys("music", [KEY_M])
	add_keys("menu", [KEY_ESCAPE])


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
	env.background_canvas_max_layer = 1  # заставка на слое 1 тоже светится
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
			sfx("beep", 300.0, 0.4, 0.2, 0.0, 1600.0)
			sfx("noise", 0.0, 0.35, 0.12)


# ---------- Машинка ----------
func build_car() -> void:
	add_child(car)
	car.z_index = 1  # твоя машинка поверх соперников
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
	if state != "race":
		gas = 0.0  # после финиша машинка катится сама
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
	throttle = maxf(gas, 0.0)
	# нитро тратится, а потом само копится
	if boost:
		nitro = maxf(nitro - delta * 0.5, 0.0)
	else:
		nitro = minf(nitro + delta * 0.12, 1.0)
	flame.emitting = fast
	var sliding := absf(s) > 120.0 and speed > 150.0
	smoke.emitting = sliding
	hit_walls(delta)
	hit_rivals()
	check_pads(fwd)
	skid_marks(sliding, fwd, side)
	check_laps()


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
	sfx("noise", 0.0, 0.18, minf(power / 900.0, 0.6))
	sfx("beep", 110.0, 0.15, minf(power / 1500.0, 0.3), 0.0, -300.0)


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


# ---------- Соперники ----------
func build_rivals() -> void:
	var colors: Array[Color] = []
	for c: Color in RIVAL_COLORS:
		if Vector3(c.r - CAR_COLOR.r, c.g - CAR_COLOR.g, c.b - CAR_COLOR.b).length() > 0.9:
			colors.append(c)  # берём цвета, не похожие на твою машинку
	for i in mini(RIVALS, RIVAL_NAMES.size()):
		var r := Rival.new()
		r.name = RIVAL_NAMES[i]
		r.color = colors[i % colors.size()]
		r.skill = RIVAL_SKILL[i]
		r.node.draw.connect(draw_car.bind(r.node, r.color))
		add_child(r.node)
		rivals.append(r)


func move_rivals(delta: float) -> void:
	var me := progress()
	for r: Rival in rivals:
		# смотрит вперёд: перед крутым поворотом сбрасывает скорость
		var a := at(r.dist + 200.0)
		var b := at(r.dist + 450.0)
		var c := at(r.dist + 700.0)
		var bend := absf((c - b).angle_to(b - a))
		var target := MAX_SPEED * 1.15 * RIVAL_SPEED * r.skill * clampf(1.1 - bend * 0.8, 0.6, 1.0)
		# далеко впереди тебя — чуть притормаживает, далеко позади — догоняет
		target *= clampf(1.0 - (r.dist - me) / 8000.0, 0.85, 1.08)
		if r.done:
			target = 300.0  # после финиша едет не спеша
		r.speed = move_toward(r.speed, target, ACCEL * 0.8 * delta)
		r.dist += r.speed * delta
		r.wobble += delta * 0.7
		place_rival(r)
		if not r.done and r.dist >= LAPS * track_len and state != "title":
			r.done = true
			r.time = clock


func place_rival(r: Rival) -> void:
	var p := at(r.dist)
	var dir := (at(r.dist + 30.0) - p).normalized()
	r.node.position = p + dir.orthogonal() * (r.lane + sin(r.wobble) * 16.0)
	r.node.rotation = dir.angle()


func hit_rivals() -> void:
	# машинки толкаются, если наехали друг на друга
	for r: Rival in rivals:
		var local := (car.position - r.node.position).rotated(-r.node.rotation)
		var e := Vector2(local.x / (70.0 * CAR_SIZE), local.y / (34.0 * CAR_SIZE)).length()
		if e >= 1.0 or e < 0.01:
			continue
		var n := (car.position - r.node.position).normalized()
		car.position = r.node.position + (local / e).rotated(r.node.rotation)
		var side := Vector2.RIGHT.rotated(r.node.rotation).orthogonal()
		r.lane = clampf(r.lane - n.dot(side) * 4.0, -TRACK_WIDTH * 0.5 + 30.0, TRACK_WIDTH * 0.5 - 30.0)
		var push := (Vector2.RIGHT.rotated(r.node.rotation) * r.speed - vel).dot(n)
		if push > 0.0:
			vel += n * push * 1.2
			r.speed = maxf(r.speed - push * 0.3, 0.0)
			if push > 120.0 and spark_wait <= 0.0:
				spark_wait = 0.15
				crash((car.position + r.node.position) / 2.0, push)


func progress() -> float:
	# сколько ты проехал с начала гонки
	var o := curve.get_closest_offset(car.position)
	if not passed_half and o > track_len * 0.5:
		o -= track_len
	return (lap - 1) * track_len + o


func update_place(delta: float) -> void:
	pass_wait -= delta
	if state == "race":
		var p := progress()
		var place := 1
		for r: Rival in rivals:
			if r.dist > p:
				place += 1
		if place < my_place:
			show_msg("ОБГОН!  Место %d" % place, 1.2)
			if pass_wait <= 0.0:
				pass_wait = 1.5
				tune([990.0, 1320.0])
		my_place = place
	place_label.text = "МЕСТО %d / %d" % [my_place, rivals.size() + 1]


func results_text() -> String:
	var rows := [[race_time, PLAYER_NAME, true]]
	for r: Rival in rivals:
		rows.append([r.time if r.done else 99999.0 - r.dist, r.name, false])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var head := "ФИНИШ!" if rivals.is_empty() else ("ПОБЕДА!" if my_place == 1 else "%d МЕСТО" % my_place)
	var text := "[center][font_size=84][color=#ffd24d]%s[/color][/font_size]\n" % head
	for i in rows.size():
		var row: Array = rows[i]
		var line := "%d.  %s   %s" % [i + 1, row[1], fmt(row[0]) if row[0] < 9999.0 else "ещё едет"]
		text += ("[color=#ffd24d]%s[/color]\n" % line) if row[2] else line + "\n"
	text += "\n[font_size=28]Рекорд круга: %s\n" % fmt(best_lap)
	text += "[color=#c9b8ff]Enter — ещё раз     Esc — меню[/color][/font_size][/center]"
	return text


# ---------- Круги и рекорд ----------
func check_laps() -> void:
	var o := curve.get_closest_offset(car.position)
	if o > track_len * 0.4 and o < track_len * 0.6:
		passed_half = true
	var crossed_forward := last_off > track_len * 0.75 and o < track_len * 0.25
	var crossed_back := last_off < track_len * 0.25 and o > track_len * 0.75
	last_off = o
	if crossed_back:
		passed_half = false
	if crossed_forward and passed_half and state == "race":
		passed_half = false
		finish_lap()


func countdown(delta: float) -> void:
	count -= delta
	big_label.text = str(ceili(count))
	if ceili(count) != beep_n and count > 0.0:
		beep_n = ceili(count)
		sfx("beep", 440.0, 0.18, 0.3)
	if count <= 0.0:
		state = "race"
		big_label.text = "ВПЕРЁД!"
		big_time = 0.8
		msg_label.text = ""
		sfx("beep", 880.0, 0.5, 0.3)


func finish_lap() -> void:
	if best_lap == 0.0 or lap_time < best_lap:
		best_lap = lap_time
		save_record()
		show_msg("НОВЫЙ РЕКОРД КРУГА!  " + fmt(lap_time), 2.0)
		tune([660.0, 880.0, 1320.0])
	else:
		show_msg("Круг %d: %s" % [lap, fmt(lap_time)], 2.0)
		tune([660.0, 990.0])
	lap_time = 0.0
	if lap >= LAPS:
		state = "finish"
		dim.visible = true
		msg_label.text = ""
		my_place = 1
		for r: Rival in rivals:
			if r.done:
				my_place += 1
		tune([523.0, 659.0, 784.0, 1047.0], 0.4)
		fireworks.emitting = my_place == 1
	else:
		lap += 1


func reset_race() -> void:
	var start_off := track_len - 110.0 - 130.0 * floori(rivals.size() / 2.0)  # ты стартуешь за соперниками
	var dir := (at(start_off + 20.0) - at(start_off - 20.0)).normalized()
	car.position = at(start_off)
	car.position += dir.orthogonal() * (62.0 if rivals.size() % 2 == 0 else -62.0)
	car.rotation = dir.angle()
	vel = Vector2.ZERO
	speed = 0.0
	nitro = 1.0
	pad_time = 0.0
	look = Vector2.ZERO
	state = "countdown"
	count = 3.0
	beep_n = 0
	lap = 1
	lap_time = 0.0
	race_time = 0.0
	clock = 0.0
	my_place = rivals.size() + 1
	passed_half = false
	last_off = start_off
	dim.visible = false
	end_label.text = ""
	msg_label.text = "НА СТАРТ!"
	for l in skids.get_children():
		l.queue_free()
	skid_l = null
	skid_r = null
	flame.emitting = false
	smoke.emitting = false
	for i in rivals.size():
		var r := rivals[i]
		r.dist = -110.0 - 130.0 * floori(i / 2.0)  # места на старте: по двое в ряд
		r.lane = 62.0 if i % 2 == 0 else -62.0
		r.speed = 0.0
		r.wobble = 0.0
		r.done = false
		r.time = 0.0
		place_rival(r)
	fireworks.emitting = false
	title_layer.visible = false
	hud.visible = true
	cam.reset_smoothing()


func load_record() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_FILE) == OK:
		best_lap = float(cfg.get_value("record", "best_lap", 0.0))


func save_record() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("record", "best_lap", best_lap)
	cfg.save(SAVE_FILE)


func fmt(t: float) -> String:
	var m := floori(t / 60.0)
	return "%d:%05.2f" % [m, t - m * 60.0]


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
	hud.layer = 2  # выше заставки, и цифры не светятся
	lap_label = add_label(40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	time_label = add_label(28, Color(0.55, 0.95, 1.0), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	time_label.offset_top = 66.0
	best_label = add_label(22, Color(1.0, 0.8, 0.3), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	best_label.offset_top = 104.0
	place_label = add_label(30, Color(1.0, 0.45, 0.85), HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	place_label.offset_top = 138.0
	speed_label = add_label(40, Color(1.0, 0.55, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP)
	var title := add_label(18, Color(0.85, 0.8, 1.0, 0.6), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
	title.text = GAME_TITLE + "  ·  автор: " + PLAYER_NAME
	var hint := add_label(17, Color(0.85, 0.8, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM)
	hint.text = "Пробел — дрифт    Shift — нитро    R — заново    M — музыка    Esc — меню"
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
	# мини-карта
	minimap.anchor_left = 1.0
	minimap.anchor_right = 1.0
	minimap.offset_left = -226.0
	minimap.offset_right = -26.0
	minimap.offset_top = 72.0
	minimap.offset_bottom = 202.0
	hud.add_child(minimap)
	minimap.draw.connect(draw_minimap)
	dim = ColorRect.new()
	dim.color = Color(0.02, 0.0, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	hud.add_child(dim)
	big_label = add_label(150, Color(1.0, 0.82, 0.3), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	big_label.offset_bottom = -280.0
	msg_label = add_label(32, Color(1.0, 0.82, 0.3), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
	msg_label.offset_top = 70.0
	end_label = RichTextLabel.new()
	end_label.bbcode_enabled = true
	end_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_label.offset_top = 90.0
	end_label.add_theme_font_size_override("normal_font_size", 38)
	end_label.add_theme_color_override("font_outline_color", Color(0.06, 0.0, 0.14))
	end_label.add_theme_constant_override("outline_size", 8)
	end_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(end_label)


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


func update_hud(delta: float) -> void:
	speed_label.text = "%d км/ч" % int(speed * 0.3)
	nitro_fill.size.x = 220.0 * nitro
	lap_label.text = "КРУГ %d / %d" % [mini(lap, LAPS), LAPS]
	time_label.text = "ВРЕМЯ  " + fmt(race_time)
	best_label.text = "РЕКОРД КРУГА  " + (fmt(best_lap) if best_lap > 0.0 else "—")
	minimap.queue_redraw()
	if msg_time > 0.0:
		msg_time -= delta
		if msg_time <= 0.0:
			msg_label.text = ""
	if big_time > 0.0:
		big_time -= delta
		if big_time <= 0.0:
			big_label.text = ""
	update_place(delta)
	if state == "finish":
		end_label.text = results_text()


func show_msg(text: String, seconds: float) -> void:
	msg_label.text = text
	msg_time = seconds


func draw_minimap() -> void:
	var box := minimap.size
	minimap.draw_rect(Rect2(Vector2.ZERO, box), Color(0.05, 0.02, 0.12, 0.6))
	var k := minf((box.x - 20.0) / bounds.size.x, (box.y - 20.0) / bounds.size.y)
	var o := box / 2.0 - bounds.get_center() * k
	var line := PackedVector2Array()
	for p in pts:
		line.append(p * k + o)
	line.append(line[0])
	minimap.draw_polyline(line, Color(0.4, 0.9, 1.0), 3.0, true)
	for r: Rival in rivals:
		minimap.draw_circle(r.node.position * k + o, 4.0, r.color.clamp())
	minimap.draw_circle(car.position * k + o, 5.0, Color(1.0, 0.4, 0.85))


# ---------- Звук и музыка ----------
func setup_sound() -> void:
	engine_sound = new_sound(-8.0)
	fx_sound = new_sound(-2.0)


func new_sound(db: float) -> AudioStreamGeneratorPlayback:
	# генератор: звук, который код сам считает число за числом
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.1
	var player := AudioStreamPlayer.new()
	player.stream = gen
	player.volume_db = db
	add_child(player)
	player.play()
	return player.get_stream_playback() as AudioStreamGeneratorPlayback


func sfx(kind: String, hz: float, length: float, vol: float, wait := 0.0, slide := 0.0) -> void:
	var s := Sfx.new()
	s.kind = kind
	s.hz = hz
	s.length = length
	s.vol = vol
	s.wait = wait
	s.slide = slide
	sounds.append(s)


func tune(notes: Array, wait := 0.0) -> void:
	# короткая мелодия: ноты по очереди
	for i in notes.size():
		sfx("beep", notes[i], 0.32 if i == notes.size() - 1 else 0.12, 0.18, wait + i * 0.1)


func sound() -> void:
	# мотор: чем быстрее едешь, тем выше гул
	var hz := 42.0 + speed / MAX_SPEED * 95.0 + (25.0 if fast else 0.0)
	var loud := VOLUME * (0.3 + 0.4 * throttle)
	if state == "title":
		loud *= 0.4
	var n := engine_sound.get_frames_available()
	var buf := PackedVector2Array()
	buf.resize(n)
	for i in n:
		eng_a = fmod(eng_a + hz / RATE, 1.0)
		eng_b = fmod(eng_b + hz * 0.5 / RATE, 1.0)
		var x := eng_a * 2.0 - 1.0 + (0.7 if eng_b < 0.5 else -0.7)
		eng_lp += (x - eng_lp) * 0.15
		buf[i] = Vector2(eng_lp, eng_lp) * loud
	if n > 0:
		engine_sound.push_buffer(buf)
	# музыка и звуки событий
	n = fx_sound.get_frames_available()
	mix.resize(n)
	mix.fill(0.0)
	if music_on:
		music()
	var alive: Array[Sfx] = []
	for s: Sfx in sounds:
		play_sfx(s)
		if s.t < s.wait + s.length:
			alive.append(s)
	sounds = alive
	buf.resize(n)
	for i in n:
		var v := clampf(mix[i] * VOLUME, -1.0, 1.0)
		buf[i] = Vector2(v, v)
	if n > 0:
		fx_sound.push_buffer(buf)


func play_sfx(s: Sfx) -> void:
	for i in mix.size():
		var t := s.t - s.wait
		s.t += 1.0 / RATE
		if t < 0.0 or t > s.length:
			continue
		var wave: float
		if s.kind == "noise":
			wave = randf_range(-1.0, 1.0)
		else:
			s.phase = fmod(s.phase + (s.hz + s.slide * t) / RATE, 1.0)
			wave = 1.0 if s.phase < 0.5 else -1.0
		var fade := 1.0 - t / s.length
		mix[i] += wave * fade * fade * s.vol


func music() -> void:
	# синтвейв: бас, арпеджио, бочка и тарелка играют ноты из CHORDS
	var step_len := RATE * 15.0 / BPM  # одна шестнадцатая доля
	for i in mix.size():
		var step := floori(song_t / step_len)
		if step != m_step:
			m_step = step
			var chord: Array = CHORDS[floori(step / 16.0) % CHORDS.size()]
			m_bass_hz = note_hz(chord[0] - 12 + (12 if step % 4 >= 2 else 0))
			m_arp_hz = note_hz(chord[step % 3] + (24 if step % 6 >= 3 else 12))
		var t := fmod(song_t, step_len) / RATE  # сколько прошло с начала шестнадцатой
		var t8 := fmod(song_t, step_len * 2.0) / RATE
		var beat := fmod(song_t, step_len * 4.0) / RATE
		var off := fmod(song_t + step_len * 2.0, step_len * 4.0) / RATE
		song_t += 1.0
		m_bass = fmod(m_bass + m_bass_hz / RATE, 1.0)
		m_arp = fmod(m_arp + m_arp_hz / RATE, 1.0)
		var s := (m_bass * 2.0 - 1.0) * 0.22 * exp(-t8 * 4.0)  # бас
		s += (0.08 if m_arp < 0.5 else -0.08) * exp(-t * 10.0)  # арпеджио
		s += sin(TAU * (50.0 * beat + 5.0 * (1.0 - exp(-beat * 30.0)))) * exp(-beat * 8.0) * 0.5  # бочка
		s += randf_range(-1.0, 1.0) * exp(-off * 70.0) * 0.06  # тарелка
		mix[i] += s * 0.5


func note_hz(note: float) -> float:
	# номер ноты → частота: нота 69 — это «ля», 440 колебаний в секунду
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


# ---------- Заставка ----------
func build_title() -> void:
	title_layer.layer = 1  # слой 1 светится, а цифры гонки (слой 2) — нет
	add_child(title_layer)
	var band := ColorRect.new()
	band.color = Color(0.03, 0.0, 0.08, 0.5)
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_layer.add_child(band)
	title_text(GAME_TITLE, 130, Color(1.4, 0.3, 1.15), -150.0)
	title_text("автор: " + PLAYER_NAME, 34, Color(0.45, 1.2, 1.7), -40.0)
	title_best = title_text("", 26, Color(1.5, 1.15, 0.4), 15.0)
	start_label = title_text("Нажми Enter — старт!", 44, Color(1.5, 1.15, 0.3), 120.0)
	title_text("Стрелки — ехать    Пробел — дрифт    Shift — нитро    M — музыка", 20, Color(0.75, 0.7, 0.95), 230.0)
	# салют для победителя
	fireworks = CPUParticles2D.new()
	fireworks.amount = 160
	fireworks.lifetime = 1.4
	fireworks.emitting = false
	fireworks.local_coords = false
	fireworks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	fireworks.emission_sphere_radius = 320.0
	fireworks.spread = 180.0
	fireworks.gravity = Vector2(0, 240)
	fireworks.initial_velocity_min = 120.0
	fireworks.initial_velocity_max = 380.0
	fireworks.scale_amount_min = 4.0
	fireworks.scale_amount_max = 9.0
	var colors := Gradient.new()
	colors.set_color(0, Color(1.9, 0.4, 1.5))
	colors.set_color(1, Color(0.7, 1.9, 0.4))
	colors.add_point(0.33, Color(0.3, 1.3, 1.9))
	colors.add_point(0.66, Color(1.9, 1.4, 0.3))
	fireworks.color_initial_ramp = colors
	var fade := Gradient.new()
	fade.set_color(0, Color(1.5, 1.5, 1.5))
	fade.set_color(1, Color(1, 1, 1, 0))
	fireworks.color_ramp = fade
	fireworks.z_index = 2
	car.add_child(fireworks)


func title_text(text: String, size: int, color: Color, y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_top = y
	l.offset_bottom = y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.0, 0.14))
	l.add_theme_constant_override("outline_size", maxi(6, int(size / 7.0)))
	title_layer.add_child(l)
	return l


func show_title() -> void:
	state = "title"
	title_layer.visible = true
	hud.visible = false
	fireworks.emitting = false
	flame.emitting = false
	smoke.emitting = false
	demo_dist = curve.get_closest_offset(car.position)
	title_best.text = ("Рекорд круга: " + fmt(best_lap)) if best_lap > 0.0 else ""


func demo(delta: float) -> void:
	# пока на экране заставка, машинка едет сама
	demo_dist += 560.0 * delta
	var dir := (at(demo_dist + 30.0) - at(demo_dist)).normalized()
	car.position = at(demo_dist)
	car.rotation = dir.angle()
	vel = dir * 560.0
	speed = 560.0
	throttle = 0.4
	move_rivals(delta)
	blink += delta
	start_label.modulate.a = 0.55 + 0.45 * sin(blink * 5.0)
