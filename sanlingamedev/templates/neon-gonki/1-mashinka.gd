extends Node2D
## НЕОН-ГОНКИ. Студия игр SANLIN.
## Этап 1 из 7: машинка
## Вся игра в одном скрипте: всё рисуется и звучит из кода, картинки не нужны.
## Управление: стрелки или WASD — ехать.

# ===== Настройки: меняй числа и смотри, что получится =====
const GAME_TITLE := "НЕОН-ГОНКИ"               # название игры
const PLAYER_NAME := "Гонщик"                  # твой ник
const MAX_SPEED := 820.0                       # самая большая скорость
const ACCEL := 520.0                           # как быстро разгоняется
const BRAKE := 950.0                           # как сильно тормозит
const TURN := 3.1                              # как быстро поворачивает
const GRIP := 7.0                              # сцепление с дорогой (меньше = больше заносит)
# Цвета. Если число в цвете больше 1, этот цвет светится.
const CAR_COLOR := Color(1.7, 0.3, 1.3)        # машинка: розовый неон
const CAR_SIZE := 1.3                          # размер машинки
const NIGHT := Color(0.02, 0.01, 0.05)         # цвет ночи

# ===== Площадка =====
var bounds := Rect2(-2000, -1250, 4000, 2500)  # где можно ездить

# ===== Машинка и эффекты =====
var car := Node2D.new()
var cam := Camera2D.new()
var vel := Vector2.ZERO
var speed := 0.0
var look := Vector2.ZERO

# ===== Экран с цифрами =====
var hud := CanvasLayer.new()
var speed_label: Label


func _ready() -> void:
	setup_keys()
	setup_glow()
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


# ---------- Площадка ----------
func build_world() -> void:
	queue_redraw()  # нарисовать площадку: это делает функция _draw()


func _draw() -> void:
	# неоновая сетка на земле
	var area := bounds.grow(1200.0)
	var grid := Color(0.5, 0.2, 1.3, 0.4)  # если число больше 1, линии светятся
	var width := 3.0
	var x := snappedf(area.position.x, 120.0)
	while x < area.end.x:
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), grid, width)
		x += 120.0
	var y := snappedf(area.position.y, 120.0)
	while y < area.end.y:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), grid, width)
		y += 120.0
	draw_rect(area, Color(0.2, 1.2, 1.9), false, 8.0)  # светящийся край площадки


# ---------- Машинка ----------
func build_car() -> void:
	add_child(car)
	car.draw.connect(draw_car.bind(car, CAR_COLOR))
	car.add_child(cam)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.make_current()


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
	# руль: чем быстрее едешь, тем лучше машинка слушается
	var fwd := Vector2.RIGHT.rotated(car.rotation)
	var f := vel.dot(fwd)
	var steer_power := clampf(absf(f) / 250.0, 0.0, 1.0) * signf(f)
	car.rotation += steer * TURN * steer_power * delta
	# скорость вперёд (f) и вбок (s)
	fwd = Vector2.RIGHT.rotated(car.rotation)
	var side := Vector2(-fwd.y, fwd.x)
	f = vel.dot(fwd)
	var s := vel.dot(side)
	var top := MAX_SPEED
	if gas > 0.0:
		f = move_toward(f, top, ACCEL * gas * delta)
	elif gas < 0.0:
		f = move_toward(f, -MAX_SPEED * 0.35, (BRAKE if f > 0.0 else ACCEL * 0.6) * -gas * delta)
	else:
		f = move_toward(f, 0.0, 200.0 * delta)
	s = lerpf(s, 0.0, clampf(GRIP * delta, 0.0, 1.0))
	vel = fwd * f + side * s
	car.position += vel * delta
	speed = absf(f)
	keep_in_area()


func keep_in_area() -> void:
	# край площадки: машинка от него отскакивает
	var area := bounds.grow(1150.0)
	var p := car.position.clamp(area.position, area.end)
	if p.x != car.position.x:
		vel.x *= -0.5
	if p.y != car.position.y:
		vel.y *= -0.5
	car.position = p


# ---------- Камера и эффекты ----------
func effects(delta: float) -> void:
	look = look.lerp(vel * 0.22, clampf(delta * 3.0, 0.0, 1.0))
	cam.offset = look
	var z := lerpf(0.9, 0.7, clampf(speed / MAX_SPEED, 0.0, 1.0))
	cam.zoom = cam.zoom.lerp(Vector2(z, z), clampf(delta * 2.0, 0.0, 1.0))


# ---------- Экран с цифрами ----------
func build_hud() -> void:
	add_child(hud)
	speed_label = add_label(40, Color(1.0, 0.55, 0.9), HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_TOP)
	var title := add_label(18, Color(0.85, 0.8, 1.0, 0.6), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_TOP)
	title.text = GAME_TITLE + "  ·  автор: " + PLAYER_NAME
	var hint := add_label(17, Color(0.85, 0.8, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_BOTTOM)
	hint.text = "Стрелки или WASD — ехать"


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
