extends Node
## 联机棋局会话(Autoload):权威服务器逻辑 + RPC + 客户端状态镜像。
## UI 层(main.gd)只负责展示,通过信号订阅状态变化。

signal view_changed()
signal status_message(text: String)
signal turn_message(text: String)
signal open_game()
signal open_menu()
signal menu_message(text: String)

var my_color: int = 0
var match_active: bool = false

var _board := GomokuState.new()
var _headless: bool = false
var _server_is_player: bool = false
var _color_by_peer: Dictionary = {}
var _host_port: int = Net.DEFAULT_PORT

func _ready() -> void:
	_connect_net_signals()

# ---------------------------------------------------------------------------
# 对外 API(客户端 UI / 专用服务器入口调用)
# ---------------------------------------------------------------------------
func start_dedicated_server(port: int) -> int:
	_headless = true
	_server_is_player = false
	_color_by_peer.clear()
	_board.reset()
	var err := Net.host_game(port, 2)
	if err != OK:
		return err
	print("[服务器] 已启动,监听端口 %d(UDP),等待两名玩家连接..." % port)
	return OK

func join_server(ip: String, port: int) -> int:
	return Net.join_game(ip, port)

func host_lan_room(port: int) -> int:
	_headless = false
	_host_port = port
	return Net.host_game(port, 1)

func request_move(x: int, y: int) -> void:
	if _board.game_over or not match_active or my_color == 0:
		return
	if _board.current_turn != my_color:
		return
	if _board.grid[y][x] != GomokuConst.EMPTY:
		return
	if _server_is_player and Net.is_host():
		_host_handle_move(x, y, 1)
	else:
		request_move_rpc.rpc_id(1, x, y)

func request_restart_match() -> void:
	if not Net.is_active():
		return
	if Net.is_host():
		if _color_by_peer.size() < 2:
			status_message.emit("还没有两名玩家,无法开始。等待对手...")
			return
		_server_restart()
	else:
		request_restart_rpc.rpc_id(1)

func leave_session() -> void:
	Net.disconnect_session()
	_reset_session()
	open_menu.emit()

func get_board_grid() -> Array:
	return _board.grid

func get_last_move() -> Vector2i:
	return _board.last_move

func is_my_turn() -> bool:
	return (not _board.game_over) and match_active and my_color != 0 and (_board.current_turn == my_color)

func is_game_over() -> bool:
	return _board.game_over

# ---------------------------------------------------------------------------
# 网络信号
# ---------------------------------------------------------------------------
func _connect_net_signals() -> void:
	if not Net.hosted.is_connected(_on_hosted):
		Net.hosted.connect(_on_hosted)
	if not Net.connection_succeeded.is_connected(_on_connection_succeeded):
		Net.connection_succeeded.connect(_on_connection_succeeded)
	if not Net.connection_failed.is_connected(_on_connection_failed):
		Net.connection_failed.connect(_on_connection_failed)
	if not Net.peer_joined.is_connected(_on_peer_joined):
		Net.peer_joined.connect(_on_peer_joined)
	if not Net.peer_left.is_connected(_on_peer_left):
		Net.peer_left.connect(_on_peer_left)
	if not Net.server_disconnected.is_connected(_on_server_disconnected):
		Net.server_disconnected.connect(_on_server_disconnected)

func _on_hosted() -> void:
	if _headless:
		_color_by_peer.clear()
		_server_is_player = false
		return
	_server_is_player = true
	_color_by_peer.clear()
	_color_by_peer[1] = GomokuConst.BLACK
	my_color = GomokuConst.BLACK
	_board.reset()
	match_active = false
	open_game.emit()
	var ips := Net.get_local_ips()
	var ip_text := "(未检测到局域网 IP)" if ips.is_empty() else ", ".join(ips)
	status_message.emit("你是主机(执黑)。\n把这个内网地址告诉同局域网好友:\n%s\n端口:%d\n\n等待对手加入..." % [ip_text, _host_port])
	_emit_turn_hint()

func _on_connection_succeeded() -> void:
	my_color = 0
	_board.reset()
	match_active = false
	open_game.emit()
	status_message.emit("已连接到服务器,等待分配棋色与对手...")
	_emit_turn_hint()

func _on_connection_failed() -> void:
	menu_message.emit("连接失败:无法连接到服务器。请确认服务器已启动、IP/端口正确,且端口已放行(UDP)。")

func _on_peer_joined(id: int) -> void:
	if not Net.is_host():
		return
	var color := _take_free_color()
	if color == 0:
		print("[服务器] 座位已满,忽略额外连接 %d" % id)
		return
	_color_by_peer[id] = color
	set_my_color_rpc.rpc_id(id, color)
	print("[服务器] 玩家 %d 加入,分配 %s。当前 %d/2。" % [id, GomokuConst.color_name(color), _color_by_peer.size()])
	if not _headless:
		status_message.emit("对手已加入!")
	_try_begin_match()

func _on_peer_left(id: int) -> void:
	if not Net.is_host():
		return
	if _color_by_peer.has(id):
		_color_by_peer.erase(id)
	print("[服务器] 玩家 %d 离开,当前 %d/2。" % [id, _color_by_peer.size()])
	_board.reset()
	match_active = false
	_broadcast_state()
	if not _headless:
		status_message.emit("对手已离开,等待新对手加入...")
	_emit_turn_hint()

func _on_server_disconnected() -> void:
	_reset_session()
	status_message.emit("与服务器的连接已断开。")
	open_menu.emit()

# ---------------------------------------------------------------------------
# 服务器:颜色分配与开局
# ---------------------------------------------------------------------------
func _take_free_color() -> int:
	var taken: Array = _color_by_peer.values()
	if not (GomokuConst.BLACK in taken):
		return GomokuConst.BLACK
	if not (GomokuConst.WHITE in taken):
		return GomokuConst.WHITE
	return 0

func _try_begin_match() -> void:
	if _color_by_peer.size() >= 2 and not match_active:
		_board.reset()
		match_active = true
		print("[服务器] 两名玩家就位,对局开始。黑棋先手。")
		_broadcast_state()
		_emit_turn_hint()

func _broadcast_state() -> void:
	if not Net.is_host():
		return
	sync_state_rpc.rpc(
		_board.flatten(),
		_board.current_turn,
		_board.last_move.x,
		_board.last_move.y,
		_board.game_over,
		match_active
	)

func _host_handle_move(x: int, y: int, sender_id: int) -> void:
	if not Net.is_host():
		return
	if _board.game_over or not match_active:
		return
	if x < 0 or x >= GomokuConst.GRID or y < 0 or y >= GomokuConst.GRID:
		return
	var sender_color: int = _color_by_peer.get(sender_id, 0)
	if sender_color == 0 or sender_color != _board.current_turn:
		return
	if _board.grid[y][x] != GomokuConst.EMPTY:
		return
	sync_move_rpc.rpc(x, y, sender_color)

func _server_restart() -> void:
	_board.reset()
	match_active = true
	print("[服务器] 重新开始一局。")
	_broadcast_state()
	status_message.emit("新的一局开始!")
	_emit_turn_hint()

func _reset_session() -> void:
	my_color = 0
	match_active = false
	_server_is_player = false
	_color_by_peer.clear()
	_board.reset()

func _emit_turn_hint() -> void:
	view_changed.emit()
	if _board.game_over:
		return
	if my_color == 0:
		turn_message.emit("已连接\n等待分配棋色...")
		return
	var my_color_text := GomokuConst.color_name(my_color)
	if not match_active:
		turn_message.emit("你执%s\n等待对手..." % my_color_text)
	elif is_my_turn():
		turn_message.emit("你执%s\n轮到你落子" % my_color_text)
	else:
		turn_message.emit("你执%s\n等待对手落子..." % my_color_text)

# ---------------------------------------------------------------------------
# RPC:服务器 -> 客户端
# ---------------------------------------------------------------------------
@rpc("authority", "call_remote", "reliable")
func set_my_color_rpc(color: int) -> void:
	my_color = color
	status_message.emit("你执%s。" % GomokuConst.color_name(color))
	_emit_turn_hint()

@rpc("authority", "call_local", "reliable")
func sync_state_rpc(flat: Array, turn: int, last_x: int, last_y: int, over: bool, active: bool) -> void:
	_board.load_flat(flat)
	_board.current_turn = turn
	_board.last_move = Vector2i(last_x, last_y)
	_board.game_over = over
	match_active = active
	_emit_turn_hint()

@rpc("authority", "call_local", "reliable")
func sync_move_rpc(x: int, y: int, color: int) -> void:
	if _board.grid.is_empty():
		_board.reset()
	_board.place(x, y, color)
	if _board.game_over:
		if not _headless:
			var who := GomokuConst.color_name(color)
			var mine := (color == my_color)
			turn_message.emit("%s 获胜!%s" % [who, "(你赢了)" if mine else "(你输了)"])
			status_message.emit("点击\"重新开始\"再来一局。")
		view_changed.emit()
		return
	_emit_turn_hint()

# ---------------------------------------------------------------------------
# RPC:客户端 -> 服务器
# ---------------------------------------------------------------------------
@rpc("any_peer", "call_remote", "reliable")
func request_move_rpc(x: int, y: int) -> void:
	if not Net.is_host():
		return
	_host_handle_move(x, y, multiplayer.get_remote_sender_id())

@rpc("any_peer", "call_remote", "reliable")
func request_restart_rpc() -> void:
	if not Net.is_host():
		return
	if _color_by_peer.size() >= 2:
		_server_restart()
