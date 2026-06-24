extends Node
## 网络管理单例(Autoload)
## 负责 P2P 直连:一方创建主机(server),另一方直接连接主机(client),无需中转服务器。

# 主机创建成功(本地已成为 server)
signal hosted
# 作为客户端成功连接到主机
signal connection_succeeded
# 作为客户端连接失败
signal connection_failed
# 有玩家(对手)连接进来(主机侧触发)
signal peer_joined(id: int)
# 玩家断线(主机或客户端均可能触发)
signal peer_left(id: int)
# 与主机断开(客户端侧:主机关闭/掉线)
signal server_disconnected

const DEFAULT_PORT := 7000

var _peer: ENetMultiplayerPeer

# 是否处于联机会话中(主机或客户端)
func is_active() -> bool:
	return multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer is ENetMultiplayerPeer

# 创建主机。返回 OK 表示成功,否则返回错误码。
# max_clients:允许的客户端数量。局域网主机自己也是玩家时填 1;专用服务器(自己不玩)填 2。
func host_game(port: int = DEFAULT_PORT, max_clients: int = 1) -> int:
	_reset_peer()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, max_clients)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	_connect_common_signals()
	hosted.emit()
	return OK

# 以客户端身份连接到指定主机。返回 OK 表示开始连接(成功/失败通过信号回报)。
func join_game(ip: String, port: int = DEFAULT_PORT) -> int:
	_reset_peer()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip, port)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	_connect_common_signals()
	return OK

# 主动断开并清理网络状态
func disconnect_session() -> void:
	_reset_peer()

# 当前节点是否为主机
func is_host() -> bool:
	return is_active() and multiplayer.is_server()

# 获取本机所有可用的局域网 IPv4 地址,供主机分享给好友
func get_local_ips() -> Array[String]:
	var result: Array[String] = []
	for addr in IP.get_local_addresses():
		# 过滤掉 IPv6 与回环地址,优先返回常见的局域网网段
		if addr.contains(":"):
			continue
		if addr == "127.0.0.1":
			continue
		result.append(addr)
	return result

func _reset_peer() -> void:
	_disconnect_common_signals()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	if _peer != null:
		_peer.close()
		_peer = null

func _connect_common_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)

func _disconnect_common_signals() -> void:
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
	if multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
	if multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.disconnect(_on_connected_to_server)
	if multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.disconnect(_on_connection_failed)
	if multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)

func _on_peer_connected(id: int) -> void:
	peer_joined.emit(id)

func _on_peer_disconnected(id: int) -> void:
	peer_left.emit(id)

func _on_connected_to_server() -> void:
	connection_succeeded.emit()

func _on_connection_failed() -> void:
	_reset_peer()
	connection_failed.emit()

func _on_server_disconnected() -> void:
	_reset_peer()
	server_disconnected.emit()
