class_name GomokuState
## 纯棋局状态:不含网络/UI,只负责棋盘数据与胜负判定。

var grid: Array = []
var current_turn: int = GomokuConst.BLACK
var last_move: Vector2i = Vector2i(-1, -1)
var game_over: bool = false

func reset() -> void:
	grid = []
	for y in GomokuConst.GRID:
		var row: Array = []
		for x in GomokuConst.GRID:
			row.append(GomokuConst.EMPTY)
		grid.append(row)
	current_turn = GomokuConst.BLACK
	last_move = Vector2i(-1, -1)
	game_over = false

func flatten() -> Array:
	var flat: Array = []
	for y in GomokuConst.GRID:
		for x in GomokuConst.GRID:
			flat.append(grid[y][x])
	return flat

func load_flat(flat: Array) -> void:
	if grid.is_empty():
		reset()
	for y in GomokuConst.GRID:
		for x in GomokuConst.GRID:
			grid[y][x] = flat[y * GomokuConst.GRID + x]

func place(x: int, y: int, color: int) -> void:
	grid[y][x] = color
	last_move = Vector2i(x, y)
	if check_win(x, y, color):
		game_over = true
	else:
		current_turn = GomokuConst.opponent(color)

func check_win(x: int, y: int, color: int) -> bool:
	var directions := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
	for d in directions:
		var count := 1
		count += _count_dir(x, y, d.x, d.y, color)
		count += _count_dir(x, y, -d.x, -d.y, color)
		if count >= 5:
			return true
	return false

func _count_dir(x: int, y: int, dx: int, dy: int, color: int) -> int:
	var n := 0
	var cx := x + dx
	var cy := y + dy
	while cx >= 0 and cx < GomokuConst.GRID and cy >= 0 and cy < GomokuConst.GRID and grid[cy][cx] == color:
		n += 1
		cx += dx
		cy += dy
	return n
