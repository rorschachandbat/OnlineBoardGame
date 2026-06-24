extends Node
## 专用服务器入口(无 UI)。
## 启动: godot --headless --path . -- --server
## 或通过 server/server_main.tscn 作为入口场景。

func _ready() -> void:
	var port := Cmdline.parse_port(Net.DEFAULT_PORT)
	var err := GameSession.start_dedicated_server(port)
	if err != OK:
		push_error("服务器启动失败,错误码 %d(端口可能被占用)" % err)
		print("[服务器] 启动失败,错误码 %d。端口 %d 可能被占用。" % [err, port])
		get_tree().quit(1)
