extends Control
## 客户端 UI 入口。专用服务器见 server/dedicated_server.gd。

func _ready() -> void:
	if Cmdline.is_server():
		get_tree().change_scene_to_file("res://server/server_main.tscn")
		return

	_build_ui()
	_connect_session_signals()
	_show_menu()
	if GameConfig.DEFAULT_SERVER_IP != "":
		_ip_input.text = GameConfig.DEFAULT_SERVER_IP

# ---- UI 引用 ----
var _menu_panel: Control
var _game_panel: Control
var _board: Board
var _status_label: Label
var _turn_label: Label
var _ip_input: LineEdit
var _port_input: LineEdit
var _menu_info: Label

func _connect_session_signals() -> void:
	GameSession.view_changed.connect(_on_view_changed)
	GameSession.status_message.connect(_set_status)
	GameSession.turn_message.connect(_set_turn)
	GameSession.open_game.connect(_show_game)
	GameSession.open_menu.connect(_show_menu)
	GameSession.menu_message.connect(_set_menu_info)

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_cjk_theme()

	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.13, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_build_menu()
	_build_game()

func _build_menu() -> void:
	_menu_panel = Control.new()
	_menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu_panel)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_panel.add_child(center)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.custom_minimum_size = Vector2(380, 0)
	center.add_child(vb)

	var title := Label.new()
	title.text = "P2P 联机五子棋"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	vb.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "点下方按钮连接联机服务器即可开始对战"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	vb.add_child(subtitle)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	vb.add_child(ip_row)

	var ip_label := Label.new()
	ip_label.text = "服务器 IP"
	ip_label.custom_minimum_size = Vector2(72, 0)
	ip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ip_row.add_child(ip_label)

	_ip_input = LineEdit.new()
	_ip_input.placeholder_text = "例如 123.45.67.89"
	_ip_input.text = "127.0.0.1"
	_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(_ip_input)

	var port_row := HBoxContainer.new()
	port_row.add_theme_constant_override("separation", 8)
	vb.add_child(port_row)

	var port_label := Label.new()
	port_label.text = "端口"
	port_label.custom_minimum_size = Vector2(72, 0)
	port_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	port_row.add_child(port_label)

	_port_input = LineEdit.new()
	_port_input.text = str(Net.DEFAULT_PORT)
	_port_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_row.add_child(_port_input)

	var connect_btn := Button.new()
	connect_btn.text = "连接服务器开始游戏"
	connect_btn.custom_minimum_size = Vector2(0, 48)
	connect_btn.pressed.connect(_on_connect_pressed)
	vb.add_child(connect_btn)

	vb.add_child(_spacer(6))
	vb.add_child(HSeparator.new())

	var lan_hint := Label.new()
	lan_hint.text = "或:同一局域网内,一人创建房间当主机(执黑),另一人填主机内网 IP 连接"
	lan_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lan_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lan_hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
	vb.add_child(lan_hint)

	var host_btn := Button.new()
	host_btn.text = "创建局域网房间(本机当主机)"
	host_btn.custom_minimum_size = Vector2(0, 40)
	host_btn.pressed.connect(_on_host_pressed)
	vb.add_child(host_btn)

	vb.add_child(_spacer(6))

	_menu_info = Label.new()
	_menu_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_info.custom_minimum_size = Vector2(0, 48)
	_menu_info.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
	vb.add_child(_menu_info)

func _build_game() -> void:
	_game_panel = Control.new()
	_game_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_game_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_game_panel.add_child(margin)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	margin.add_child(hb)

	var board_wrap := CenterContainer.new()
	board_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(board_wrap)

	_board = Board.new()
	_board.cell_clicked.connect(_on_cell_clicked)
	board_wrap.add_child(_board)

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 14)
	side.custom_minimum_size = Vector2(220, 0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(side)

	_turn_label = Label.new()
	_turn_label.add_theme_font_size_override("font_size", 22)
	_turn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_turn_label)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	side.add_child(_status_label)

	side.add_child(_spacer(8))

	var restart_btn := Button.new()
	restart_btn.text = "重新开始"
	restart_btn.custom_minimum_size = Vector2(0, 40)
	restart_btn.pressed.connect(func(): GameSession.request_restart_match())
	side.add_child(restart_btn)

	var leave_btn := Button.new()
	leave_btn.text = "退出"
	leave_btn.custom_minimum_size = Vector2(0, 40)
	leave_btn.pressed.connect(func(): GameSession.leave_session())
	side.add_child(leave_btn)

func _apply_cjk_theme() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC",
		"SimHei", "Heiti SC", "WenQuanYi Micro Hei", "sans-serif"
	])
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 18
	theme = th

func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	return s

func _set_status(t: String) -> void:
	if _status_label != null:
		_status_label.text = t

func _set_turn(t: String) -> void:
	if _turn_label != null:
		_turn_label.text = t

func _set_menu_info(t: String) -> void:
	if _menu_info != null:
		_menu_info.text = t

func _on_connect_pressed() -> void:
	var ip := _ip_input.text.strip_edges()
	if ip.is_empty():
		_set_menu_info("请先填写服务器 IP。")
		return
	var port := _parse_port()
	var err := GameSession.join_server(ip, port)
	if err != OK:
		_set_menu_info("连接发起失败(错误码 %d),请检查 IP/端口。" % err)
		return
	_set_menu_info("正在连接 %s:%d ..." % [ip, port])

func _on_host_pressed() -> void:
	var err := GameSession.host_lan_room(_parse_port())
	if err != OK:
		_set_menu_info("创建房间失败(错误码 %d),端口可能被占用,换个端口试试。" % err)

func _parse_port() -> int:
	var p := int(_port_input.text.strip_edges())
	if p <= 0 or p > 65535:
		p = Net.DEFAULT_PORT
		_port_input.text = str(p)
	return p

func _on_cell_clicked(x: int, y: int) -> void:
	GameSession.request_move(x, y)

func _on_view_changed() -> void:
	if _board == null:
		return
	_board.update_view(
		GameSession.get_board_grid(),
		GameSession.get_last_move(),
		GameSession.is_my_turn()
	)

func _show_menu() -> void:
	if _menu_panel != null:
		_menu_panel.visible = true
	if _game_panel != null:
		_game_panel.visible = false

func _show_game() -> void:
	if _menu_panel != null:
		_menu_panel.visible = false
	if _game_panel != null:
		_game_panel.visible = true
	_on_view_changed()
