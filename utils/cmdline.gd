class_name Cmdline
## 命令行参数解析。

static func all_args() -> PackedStringArray:
	var combined := PackedStringArray()
	combined.append_array(OS.get_cmdline_args())
	combined.append_array(OS.get_cmdline_user_args())
	return combined

static func is_server() -> bool:
	var args := all_args()
	return args.has("--server") or args.has("server")

static func parse_port(default_port: int = 7000) -> int:
	for a in all_args():
		if a.begins_with("--port="):
			var p := int(a.substr(7))
			if p > 0 and p <= 65535:
				return p
	return default_port
