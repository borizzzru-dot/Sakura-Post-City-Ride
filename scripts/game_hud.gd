class_name PostalHUD
extends Control
## Landscape HUD and multi-finger controls. Menu controls use real Godot
## Buttons; driving uses indexed touches so steering and throttle coexist.

signal start_requested
signal shift_requested
signal free_requested
signal pause_requested
signal resume_requested
signal restart_requested
signal menu_requested
signal deliver_requested
signal camera_requested
signal reset_requested
signal quality_requested
signal portrait_requested

const INK := Color("#132d3a")
const CREAM := Color("#fff6e6")
const GOLD := Color("#ffd17c")
const PINK := Color("#f8a8b5")
const TEAL := Color("#65d9c2")
const MUTED := Color("#bdd0d1")
const DARK_GLASS := Color(0.055, 0.12, 0.16, 0.91)
const JOY_RADIUS: float = 76.0
const GAS_RADIUS: float = 57.0
const BRAKE_RADIUS: float = 48.0
const MAIL_RADIUS: float = 55.0

var mode: String = "menu"
var menu_panel: PanelContainer
var pause_panel: PanelContainer
var results_panel: PanelContainer
var results_again: Button
var menu_start_button: Button
var portrait_button: Button
var pause_resume_button: Button
var pause_restart_button: Button
var pause_menu_button: Button
var pause_touch_index: int = -1
var pause_touch_button: Button
var story_description: Label
var chapter_title: Label
var free_button: Button
var world_bounds := Rect2(-240.0,-110.0,480.0,380.0)
var play_kind: String = "story"
var quality_button: Button
var menu_record_label: Label
var menu_rank_label: Label
var results_title: Label
var results_detail: Label
var pause_button: Button
var camera_button: Button
var reset_button: Button
var font: Font
var bold: Font
var safe_left: float = 0.0
var safe_right: float = 0.0
var safe_top: float = 0.0
var safe_bottom: float = 0.0
var stick_center: Vector2
var gas_center: Vector2
var brake_center: Vector2
var mail_center: Vector2
var map_rect: Rect2
var joy_vector: Vector2 = Vector2.ZERO
var touches: Dictionary = {}
var stick_finger: int = -99999
var score: int = 0
var letters: int = 0
var total: int = 0
var seconds_left: float = 300.0
var target_name: String = ""
var target_distance: float = INF
var can_deliver: bool = false
var near_target: bool = false
var direction_angle: float = 0.0
var rider_position: Vector3
var rider_yaw: float = 0.0
var speed_kmh: float = 0.0
var route_points: Array[Dictionary] = []
var current_index: int = 0
var toast_text: String = ""
var toast_time: float = 0.0
var quality: String = "balanced"
var _styles: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font = ThemeDB.fallback_font
	var variation := FontVariation.new()
	variation.base_font = font
	variation.variation_embolden = 0.45
	bold = variation
	_build_menu()
	_build_pause()
	_build_results()
	portrait_button = _button("Сакура • портрет")
	portrait_button.name = "PortraitView"
	add_child(portrait_button)
	portrait_button.pressed.connect(func() -> void: portrait_requested.emit())
	pause_button = _button("Ⅱ  ПАУЗА", false)
	pause_button.name = "PauseRide"
	add_child(pause_button)
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	camera_button = _button("ВИД", false)
	camera_button.name = "CameraView"
	add_child(camera_button)
	camera_button.pressed.connect(func() -> void: camera_requested.emit())
	reset_button = _button("↺  К ПОЧТЕ", false)
	reset_button.name = "ResetPosition"
	add_child(reset_button)
	reset_button.pressed.connect(func() -> void: reset_requested.emit())
	resized.connect(_layout)
	_layout()
	set_mode("menu")
	set_process_input(true)

func _panel_style(color: Color, radius: int = 18, border: Color = Color(1,1,1,0.13)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

func _button(text: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 46 if not primary else 54)
	button.add_theme_font_override("font", bold)
	button.add_theme_font_size_override("font_size", 18 if primary else 15)
	button.add_theme_color_override("font_color", INK if primary else CREAM)
	button.add_theme_color_override("font_hover_color", INK if primary else CREAM)
	button.add_theme_color_override("font_pressed_color", INK if primary else CREAM)
	var normal: Color = GOLD if primary else Color(0.12,0.23,0.28,0.94)
	var hover: Color = Color("#ffe2a4") if primary else Color("#355a62")
	var pressed: Color = Color("#e9b35e") if primary else Color("#28434e")
	button.add_theme_stylebox_override("normal", _panel_style(normal, 13))
	button.add_theme_stylebox_override("hover", _panel_style(hover, 13))
	button.add_theme_stylebox_override("pressed", _panel_style(pressed, 13))
	var focus := _panel_style(Color(0,0,0,0), 13, CREAM)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button

func _label(text: String, font_size: int, color: Color = CREAM, strong: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", bold if strong else font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _box(panel: PanelContainer, padding: int = 28) -> VBoxContainer:
	panel.add_theme_stylebox_override("panel", _panel_style(DARK_GLASS, 28, Color(1,1,1,0.18)))
	var margin := MarginContainer.new()
	for prop in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(prop, padding)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	margin.add_child(content)
	return content

func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.name = "MainMenu"
	add_child(menu_panel)
	var content: VBoxContainer = _box(menu_panel, 18)
	content.add_theme_constant_override("separation", 7)
	var eyebrow := _label("ПОЧТОВАЯ СЛУЖБА • SAKURA", 15, TEAL, true)
	content.add_child(eyebrow)
	var title := _label("SAKURA POST", 36, CREAM, true)
	content.add_child(title)
	content.add_child(_label("ПУТЬ ПОЧТАЛЬОНКИ", 23, PINK, true))
	chapter_title = _label("", 19, GOLD, true)
	content.add_child(chapter_title)
	story_description = _label("", 16, CREAM)
	story_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_description.custom_minimum_size.x = 350
	content.add_child(story_description)
	menu_rank_label = _label("НОВИЧОК • ПЕРВАЯ СМЕНА", 15, GOLD, true)
	content.add_child(menu_rank_label)
	menu_record_label = _label("Рекорд: 0    •    Писем: 0", 17, MUTED)
	content.add_child(menu_record_label)
	menu_start_button = _button("ПРОДОЛЖИТЬ ИСТОРИЮ ›", true)
	menu_start_button.name = "StartRide"
	content.add_child(menu_start_button)
	menu_start_button.pressed.connect(func() -> void: start_requested.emit())
	var jobs := HBoxContainer.new()
	content.add_child(jobs)
	var shift := _button("Смена на время")
	shift.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs.add_child(shift)
	shift.pressed.connect(func() -> void: shift_requested.emit())
	free_button = _button("Свободная поездка")
	free_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jobs.add_child(free_button)
	free_button.pressed.connect(func() -> void: free_requested.emit())
	quality_button = _button("Графика: сбалансированная", false)
	content.add_child(quality_button)
	quality_button.pressed.connect(func() -> void: quality_requested.emit())
	var help := _label("Руль слева · толчок и тормоз справа\nОстановись у адреса и нажми «Письмо».", 15, MUTED)
	content.add_child(help)

func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.name = "PauseMenu"
	add_child(pause_panel)
	var content := _box(pause_panel, 26)
	content.add_child(_label("ПАУЗА", 34, CREAM, true))
	content.add_child(_label("Письма подождут. Продолжай, когда удобно.", 16, MUTED))
	pause_resume_button = _button("ПРОДОЛЖИТЬ", true)
	content.add_child(pause_resume_button)
	pause_resume_button.pressed.connect(func() -> void: resume_requested.emit())
	pause_restart_button = _button("Начать смену заново")
	content.add_child(pause_restart_button)
	pause_restart_button.pressed.connect(func() -> void: restart_requested.emit())
	pause_menu_button = _button("В главное меню")
	content.add_child(pause_menu_button)
	pause_menu_button.pressed.connect(func() -> void: menu_requested.emit())

func _build_results() -> void:
	results_panel = PanelContainer.new()
	results_panel.name = "ShiftResults"
	add_child(results_panel)
	var content := _box(results_panel, 20)
	content.add_theme_constant_override("separation",8)
	results_title = _label("СМЕНА ЗАВЕРШЕНА", 31, GOLD, true)
	content.add_child(results_title)
	results_detail = _label("", 18, CREAM)
	results_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A hidden results panel starts at width zero; a minimum readable width
	# prevents autowrap calculating hundreds of one-character rows.
	results_detail.custom_minimum_size.x = 390.0
	content.add_child(results_detail)
	results_again = _button("НОВАЯ СМЕНА  ›", true)
	content.add_child(results_again)
	results_again.pressed.connect(func() -> void: restart_requested.emit())
	var menu := _button("Главное меню")
	content.add_child(menu)
	menu.pressed.connect(func() -> void: menu_requested.emit())

func set_records(best: int, delivered_count: int, next_quality: String) -> void:
	menu_record_label.text = "Рекорд: %d  •  Писем: %d\nПечати: %d/51  •  Маршруты: %d" % [best, delivered_count,ScoreStore.stamps.size(),ScoreStore.free_routes]
	var rank: String = "НОВИЧОК"
	if delivered_count >= 30:
		rank = "ЗВЕЗДА САКУРЫ"
	elif delivered_count >= 10:
		rank = "ГОРОДСКОЙ КУРЬЕР"
	menu_rank_label.text = rank
	quality = next_quality
	quality_button.text = "Графика: высокая" if quality == "high" else "Графика: сбалансированная"

func set_results(points: int, delivered_count: int, planned: int, bonus: int, best: int, saved: bool) -> void:
	results_again.text = "НОВАЯ СМЕНА  ›"
	results_title.text = "ВСЯ ПОЧТА ДОСТАВЛЕНА!" if delivered_count == planned else "СМЕНА ЗАВЕРШЕНА"
	results_detail.text = "Доставлено: %d из %d\nЗа письма: %d\nБонус за время: +%d\nИТОГО: %d баллов\nЛучший результат: %d" % [delivered_count, planned, delivered_count * DeliverySession.POINTS_PER_LETTER, bonus, points, best]
	if not saved:
		results_detail.text += "\nНе удалось сохранить результат на устройстве."

func set_mode(next: String) -> void:
	mode = next
	menu_panel.visible = mode == "menu"
	portrait_button.visible = mode == "menu"
	pause_panel.visible = mode == "paused"
	results_panel.visible = mode == "results"
	var playing: bool = mode == "playing"
	pause_button.visible = playing
	camera_button.visible = playing
	reset_button.visible = playing
	if not playing:
		clear_touch()
	queue_redraw()

func _layout() -> void:
	if not is_instance_valid(menu_panel) or not is_instance_valid(pause_button):
		return
	var w: float = maxf(size.x, 640.0)
	var h: float = maxf(size.y, 360.0)
	safe_left = 0.0
	safe_right = 0.0
	safe_top = 0.0
	safe_bottom = 0.0
	if OS.has_feature("android"):
		var screen_size: Vector2i = DisplayServer.screen_get_size()
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if screen_size.x > 0 and screen_size.y > 0 and safe.size.x > 0:
			safe_left = clampf(float(safe.position.x) / screen_size.x * w, 0.0, 100.0)
			safe_top = clampf(float(safe.position.y) / screen_size.y * h, 0.0, 100.0)
			safe_right = clampf(float(screen_size.x - safe.end.x) / screen_size.x * w, 0.0, 100.0)
			safe_bottom = clampf(float(screen_size.y - safe.end.y) / screen_size.y * h, 0.0, 100.0)
	var panel_width: float = clampf(w * 0.44, 455.0, 550.0)
	menu_panel.size = Vector2(panel_width, 0.0)
	menu_panel.position = Vector2(safe_left + 34.0, maxf(safe_top+18.0, (h - menu_panel.size.y) / 2.0))
	var center_width: float = clampf(w * 0.49, 440.0, 650.0)
	for panel in [pause_panel, results_panel]:
		panel.size = Vector2(center_width, 0.0)
		panel.position = (Vector2(w, h) - panel.size) * 0.5
	stick_center = Vector2(safe_left + 127.0, h - safe_bottom - 117.0)
	gas_center = Vector2(w - safe_right - 105.0, h - safe_bottom - 106.0)
	brake_center = Vector2(w - safe_right - 235.0, h - safe_bottom - 81.0)
	mail_center = Vector2(w - safe_right - 105.0, h - safe_bottom - 244.0)
	map_rect = Rect2(w - safe_right - 202.0, safe_top + 75.0, 180.0, 160.0)
	pause_button.position = Vector2(w - safe_right - 118.0, safe_top + 16.0)
	pause_button.size = Vector2(96.0, 44.0)
	camera_button.position = Vector2(w - safe_right - 202.0, safe_top + 16.0)
	camera_button.size = Vector2(78.0, 44.0)
	reset_button.position = Vector2(map_rect.position.x, map_rect.end.y + 9.0)
	reset_button.size = Vector2(map_rect.size.x, 40.0)
	portrait_button.position = Vector2(w-safe_right-250.0,h-safe_bottom-74.0)
	portrait_button.size = Vector2(220.0,46.0)
	queue_redraw()

func update_game(points: int, count: int, max_count: int, left: float, name: String,
		distance: float, eligible: bool, nearby: bool, angle: float, position: Vector3,
		yaw: float, kmh: float, route: Array[Dictionary], index: int) -> void:
	score = points
	letters = count
	total = max_count
	seconds_left = left
	target_name = name
	target_distance = distance
	can_deliver = eligible
	near_target = nearby
	direction_angle = angle
	rider_position = position
	rider_yaw = yaw
	speed_kmh = kmh
	route_points = route
	current_index = index
	queue_redraw()

func notify(message: String, duration: float = 2.5) -> void:
	toast_text = message
	toast_time = duration
	queue_redraw()

func _process(delta: float) -> void:
	if toast_time > 0.0:
		toast_time = maxf(0.0, toast_time - delta)
		queue_redraw()

func _style(color: Color, radius: int) -> StyleBoxFlat:
	var key: String = color.to_html() + str(radius)
	if not _styles.has(key):
		_styles[key] = _panel_style(color, radius)
	return _styles[key] as StyleBoxFlat

func _glass(rect: Rect2, color: Color = DARK_GLASS, radius: int = 18) -> void:
	draw_style_box(_style(color, radius), rect)

func _text(text: String, position: Vector2, sz: int = 18, color: Color = CREAM, strong: bool = false) -> void:
	draw_string(bold if strong else font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, sz, color)

func _center(text: String, x: float, baseline: float, width: float, sz: int, color: Color = CREAM, strong: bool = false) -> void:
	draw_string(bold if strong else font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, width, sz, color)

func _fit(text: String, width: float, sz: int) -> String:
	if bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= width:
		return text
	var trimmed: String = text
	while trimmed.length() > 2 and bold.get_string_size(trimmed + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > width:
		trimmed = trimmed.left(trimmed.length() - 1)
	return trimmed + "…"

func _draw() -> void:
	if font == null:
		return
	if mode != "playing":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.025,0.067,0.09,0.18 if mode=="menu" else 0.57))
		return
	var left: float = safe_left + 22.0
	var top: float = safe_top + 16.0
	var w: float = size.x
	var h: float = size.y
	_glass(Rect2(left,top,220,102),DARK_GLASS,20)
	_text("БАЛЛЫ", Vector2(left+16,top+25), 13, MUTED, true)
	_text(str(score), Vector2(left+16,top+61), 32, GOLD, true)
	_text("ПИСЬМА  %d / %d" % [letters,total], Vector2(left+16,top+86), 15, CREAM, true)
	var time_rect := Rect2(left,top+113,166,57)
	_glass(time_rect,DARK_GLASS,14)
	var secs: int = ceili(maxf(0.0,seconds_left))
	_text("СМЕНА" if seconds_left>=0.0 else ("ИСТОРИЯ" if play_kind=="story" else "ПРОГУЛКА"),time_rect.position+Vector2(14,19),12,MUTED,true)
	_text(("%02d:%02d" % [floori(float(secs)/60.0),secs%60]) if seconds_left>=0.0 else "Без таймера",time_rect.position+Vector2(14,44),20,GOLD if secs>30 or seconds_left<0.0 else PINK,true)
	var target_width: float = clampf(w * 0.37, 390.0, 540.0)
	var target := Rect2((w-target_width)*0.5,top,target_width,92)
	_glass(target,DARK_GLASS,20)
	var center: Vector2 = target.position + Vector2(43,46)
	draw_circle(center,29,Color(0.23,0.37,0.41,0.96))
	var point := Vector2(sin(direction_angle),-cos(direction_angle))
	var side := Vector2(-point.y,point.x)
	draw_colored_polygon(PackedVector2Array([center+point*21,center-point*12+side*10,center-point*5,center-point*12-side*10]),GOLD)
	_text("СЛЕДУЮЩИЙ АДРЕС",target.position+Vector2(83,24),13,MUTED,true)
	_text(_fit(target_name,target_width-100.0,23),target.position+Vector2(83,51),23,CREAM,true)
	var hint: String = "Письмо готово к вручению" if can_deliver else "Остановись у ящика" if near_target else "%d м • следуй к метке" % roundi(target_distance if is_finite(target_distance) else 0.0)
	_text(hint,target.position+Vector2(83,76),15,TEAL if can_deliver else GOLD)
	_draw_map()
	# Controls
	draw_circle(stick_center, JOY_RADIUS+5.0, Color(0.06,0.10,0.14,0.60))
	draw_circle(stick_center, JOY_RADIUS,Color(0.14,0.27,0.32,0.80))
	draw_arc(stick_center, JOY_RADIUS,0,TAU,64,Color(1,1,1,0.28),2.0,true)
	var knob: Vector2 = stick_center + joy_vector * 39.0
	draw_circle(knob,32,Color("#bdd8d6"))
	draw_circle(knob,26,Color("#e8f0e7"))
	_glass(Rect2(stick_center.x-47,stick_center.y+JOY_RADIUS+5,94,26),DARK_GLASS,13)
	_center("РУЛЬ",stick_center.x-47,stick_center.y+JOY_RADIUS+24,94,15,CREAM,true)
	_draw_control(gas_center,GAS_RADIUS,"ТОЛЧОК",has_role("gas"),Color("#71d6b7"),"up")
	_draw_control(brake_center,BRAKE_RADIUS,"ТОРМОЗ",has_role("brake"),PINK,"stop")
	_draw_control(mail_center,MAIL_RADIUS,"ПИСЬМО",can_deliver,GOLD,"mail")
	var speed := Rect2((w-174)*0.5,h-safe_bottom-83.0,174,62)
	_glass(speed,DARK_GLASS,22)
	_center("%d км/ч" % roundi(speed_kmh),speed.position.x,speed.position.y+34,speed.size.x,23,CREAM,true)
	_center("САМОКАТ",speed.position.x,speed.position.y+51,speed.size.x,11,MUTED)
	if toast_time > 0.0 and not toast_text.is_empty():
		var popup_width: float = minf(w-470, 690.0)
		var lines: Array[String] = []
		var line: String = ""
		for word in toast_text.split(" "):
			var next: String = word if line.is_empty() else line+" "+word
			if bold.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x > popup_width-32 and not line.is_empty():
				lines.append(line)
				line = word
			else:
				line = next
		if not line.is_empty():
			lines.append(line)
		var popup_height: float = 24.0 + lines.size()*26.0
		var popup := Rect2((w-popup_width)*0.5,safe_top+119.0,popup_width,popup_height)
		_glass(popup,Color(0.055,0.12,0.15,0.96),17)
		for i in range(lines.size()):
			_center(lines[i],popup.position.x,popup.position.y+28.0+i*26.0,popup.size.x,20,GOLD,true)

func _draw_control(center: Vector2, radius: float, title: String, active: bool, accent: Color, icon: String) -> void:
	var shade: Color = accent if active else Color(0.11,0.22,0.27,0.93)
	var fg: Color = INK if active else accent
	draw_circle(center,radius+4,Color(0.025,0.07,0.10,0.55))
	draw_circle(center,radius,shade)
	draw_arc(center,radius-1,0,TAU,56,Color(1,1,1,0.34),2.0,true)
	var p: Vector2 = center + Vector2(0,-9)
	if icon=="up":
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-19),p+Vector2(-17,3),p+Vector2(-7,3),p+Vector2(-7,18),p+Vector2(7,18),p+Vector2(7,3),p+Vector2(17,3)]),fg)
	elif icon=="stop":
		draw_rect(Rect2(p-Vector2(15,15),Vector2(30,30)),fg)
	else:
		var envelope := Rect2(p-Vector2(22,15),Vector2(44,30))
		draw_rect(envelope,fg,false,3.0)
		draw_polyline(PackedVector2Array([envelope.position,p+Vector2(0,3),Vector2(envelope.end.x,envelope.position.y)]),fg,2.6,true)
	_center(title,center.x-radius,center.y+radius*0.64,radius*2.0,14,INK if active else CREAM,true)

func _map_point(world: Vector3) -> Vector2:
	var u: float = clampf((world.x - world_bounds.position.x) / world_bounds.size.x, 0.0, 1.0)
	var v: float = clampf((world_bounds.end.y - world.z) / world_bounds.size.y, 0.0, 1.0)
	return map_rect.position + Vector2(10,10) + Vector2(u,v) * (map_rect.size - Vector2(20,20))

func _draw_map() -> void:
	_glass(map_rect,Color(0.06,0.14,0.17,0.94),20)
	for x in [-195.0,-125.0,-45.0,0.0,45.0,125.0,195.0]:
		draw_line(_map_point(Vector3(x,0,world_bounds.position.y)),_map_point(Vector3(x,0,world_bounds.end.y)),Color("#4f6669"),4.0,true)
	for z in [-55.0,0.0,55.0,110.0,165.0,220.0]:
		draw_line(_map_point(Vector3(world_bounds.position.x,0,z)),_map_point(Vector3(world_bounds.end.x,0,z)),Color("#4f6669"),4.0,true)
	for i in range(route_points.size()):
		var p: Vector3 = route_points[i]["position"]
		var pos: Vector2 = _map_point(p)
		var color: Color = GOLD if i==current_index else Color("#72928d") if i>current_index else Color("#354645")
		draw_circle(pos,5.0 if i==current_index else 3.0,color)
		if i==current_index:
			draw_arc(pos,8.5,0,TAU,18,GOLD,1.5,true)
	var own: Vector2 = _map_point(rider_position)
	var forward := Vector2(sin(rider_yaw),-cos(rider_yaw))
	var right := Vector2(-forward.y,forward.x)
	draw_colored_polygon(PackedVector2Array([own+forward*9,own-forward*5+right*5,own-forward*5-right*5]),TEAL)
	_text("КАРТА",map_rect.position+Vector2(12,20),11,CREAM,true)

func has_role(role: String) -> bool:
	return touches.values().has(role)

func drive_steering() -> float:
	return joy_vector.x

func drive_throttle() -> float:
	if has_role("gas"):
		return 1.0
	return -joy_vector.y if absf(joy_vector.y) > 0.15 else 0.0

func drive_brake() -> bool:
	return has_role("brake")

func clear_touch() -> void:
	pause_touch_index = -1
	pause_touch_button = null
	touches.clear()
	stick_finger = -99999
	joy_vector = Vector2.ZERO

func _role_at(p: Vector2) -> String:
	if p.distance_to(stick_center) <= JOY_RADIUS+12:
		return "stick"
	if p.distance_to(gas_center) <= GAS_RADIUS+10:
		return "gas"
	if p.distance_to(brake_center) <= BRAKE_RADIUS+10:
		return "brake"
	if p.distance_to(mail_center) <= MAIL_RADIUS+10:
		return "mail"
	return ""

func _touch_start(index: int, position: Vector2) -> bool:
	var role: String = _role_at(position)
	if role.is_empty():
		return false
	if role=="stick":
		if stick_finger != -99999:
			return true
		stick_finger = index
		_update_stick(position)
	touches[index] = role
	if role=="mail":
		deliver_requested.emit()
	queue_redraw()
	return true

func _update_stick(position: Vector2) -> void:
	var offset: Vector2 = (position-stick_center)/56.0
	joy_vector = offset.limit_length(1.0)
	if joy_vector.length() < 0.10:
		joy_vector = Vector2.ZERO

func _touch_end(index: int) -> bool:
	if not touches.has(index):
		return false
	touches.erase(index)
	if stick_finger == index:
		stick_finger = -99999
		joy_vector = Vector2.ZERO
	queue_redraw()
	return true

func _foreground_probe() -> void:
	# Diagnostic-only repaint. The real pause button stays at same location,
	# but its caption changes clearly, proving this isn't a stale surface.
	for index in range(5):
		if mode!="paused":
			return
		pause_resume_button.text = "ПРОДОЛЖИТЬ • " + ("А" if index%2==0 else "Б")
		print("SAKURA_QA_PROBE_FRAME ",index," bounds=",pause_resume_button.get_global_rect())
		await get_tree().create_timer(0.8,true).timeout

func _paused_touch(event: InputEventScreenTouch) -> void:
	if OS.is_debug_build():
		print("SAKURA_QA_PAUSED_EVENT pos=",event.position," pressed=",event.pressed," button=",pause_resume_button.get_global_rect())
	# Android's compatibility mouse-emulation can retain stale press state
	# across Activity suspension. Use the actual touch sequence for pause UI.
	if event.pressed and not event.canceled:
		if pause_touch_button != null:
			get_viewport().set_input_as_handled()
			return
		for button: Button in [pause_resume_button,pause_restart_button,pause_menu_button]:
			if button.get_global_rect().has_point(event.position):
				pause_touch_index = event.index
				pause_touch_button = button
				get_viewport().set_input_as_handled()
				if OS.is_debug_build():
					print("SAKURA_QA_PAUSE_TOUCH_DOWN")
				return
	elif event.index == pause_touch_index and pause_touch_button != null:
		var button: Button = pause_touch_button
		pause_touch_button = null
		pause_touch_index = -1
		get_viewport().set_input_as_handled()
		if OS.is_debug_build():
			print("SAKURA_QA_PAUSE_TOUCH_UP")
		if not event.canceled and button.get_global_rect().has_point(event.position):
			button.pressed.emit()

func _input(event: InputEvent) -> void:
	if mode == "paused" and OS.is_debug_build() and (event is InputEventScreenTouch or event is InputEventMouseButton):
		print("SAKURA_QA_INPUT ",event.as_text())
	if mode == "paused" and event is InputEventScreenTouch:
		_paused_touch(event as InputEventScreenTouch)
		return
	if mode != "playing":
		return
	var consumed: bool = false
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed and not touch.canceled:
			consumed = _touch_start(touch.index, touch.position)
		else:
			consumed = _touch_end(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == stick_finger:
			_update_stick(drag.position)
			queue_redraw()
		consumed = touches.has(drag.index)
	elif not OS.has_feature("mobile") and event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			consumed = _touch_start(-100, mouse.position) if mouse.pressed else _touch_end(-100)
	elif not OS.has_feature("mobile") and event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if stick_finger == -100:
			_update_stick(motion.position)
			queue_redraw()
			consumed = true
	if consumed:
		get_viewport().set_input_as_handled()

func set_story(chapter: int) -> void:
	chapter_title.text = CourierStory.title(chapter)
	story_description.text = CourierStory.intro(chapter) if chapter < 4 else "Все четыре района открыты. Сакура ждёт новых писем и встреч. Продолжай историю, проходи смены или спокойно исследуй город."
	menu_start_button.text = ("НАЧАТЬ ИСТОРИЮ ›" if chapter == 0 and ScoreStore.story_checkpoint.is_empty() else "ПРОДОЛЖИТЬ ИСТОРИЮ ›") if chapter < 4 else "ПОВТОРИТЬ МАРШРУТ ›"
	_layout()
	call_deferred("_layout")

func set_chapter_result(chapter: int, final_reply: String = "") -> void:
	results_title.text = "ИСТОРИЯ ЗАВЕРШЕНА" if chapter == 3 else "ГЛАВА ЗАВЕРШЕНА"
	results_again.text = "ПОВТОРИТЬ МАРШРУТ ›" if chapter == 3 else "СЛЕДУЮЩАЯ ГЛАВА ›"
	results_detail.text += "\n\n"+final_reply+"\n\n"+CourierStory.ending(chapter)
	_layout()
	call_deferred("_layout")
