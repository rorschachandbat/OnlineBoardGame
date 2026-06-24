extends Control
class_name Board
## 五子棋棋盘:负责绘制网格、棋子、最后一手标记,并把点击转换为棋盘坐标。
## 不含任何游戏规则逻辑,规则由 main.gd 处理。

# 玩家点击了某个交叉点(已落在合法范围内)
signal cell_clicked(x: int, y: int)

const GRID := GomokuConst.GRID            # 15x15 标准棋盘
const CELL := 40.0          # 相邻交叉点像素间距
const MARGIN := 30.0        # 棋盘外边距

# 棋盘状态:GRID x GRID 的二维数组,0=空 1=黑 2=白。由 main.gd 注入。
var _state: Array = []
var _last_move := Vector2i(-1, -1)
var _interactive := true    # 当前是否允许点击(非自己回合/游戏结束时为 false)

func _ready() -> void:
	var size_px := MARGIN * 2.0 + CELL * float(GRID - 1)
	custom_minimum_size = Vector2(size_px, size_px)

# 由外部更新棋盘显示
func update_view(state: Array, last_move: Vector2i, interactive: bool) -> void:
	_state = state
	_last_move = last_move
	_interactive = interactive
	queue_redraw()

func _draw() -> void:
	var board_px := CELL * float(GRID - 1)

	# 木质背景
	draw_rect(Rect2(Vector2.ZERO, custom_minimum_size), Color(0.85, 0.66, 0.38))

	# 网格线
	for i in GRID:
		var off := MARGIN + float(i) * CELL
		draw_line(Vector2(MARGIN, off), Vector2(MARGIN + board_px, off), Color(0.15, 0.1, 0.05), 1.5)
		draw_line(Vector2(off, MARGIN), Vector2(off, MARGIN + board_px), Color(0.15, 0.1, 0.05), 1.5)

	# 星位(天元 + 四个小星)
	var stars := [Vector2i(3, 3), Vector2i(11, 3), Vector2i(3, 11), Vector2i(11, 11), Vector2i(7, 7)]
	for s in stars:
		draw_circle(_cell_to_pixel(s.x, s.y), 4.0, Color(0.15, 0.1, 0.05))

	# 棋子
	if not _state.is_empty():
		for y in GRID:
			for x in GRID:
				var v: int = _state[y][x]
				if v == 0:
					continue
				var center := _cell_to_pixel(x, y)
				var radius := CELL * 0.42
				var stone_color := Color.BLACK if v == 1 else Color.WHITE
				draw_circle(center, radius, stone_color)
				draw_arc(center, radius, 0.0, TAU, 48, Color(0, 0, 0, 0.45), 1.5, true)

	# 最后一手红色标记
	if _last_move.x >= 0:
		var c := _cell_to_pixel(_last_move.x, _last_move.y)
		draw_arc(c, CELL * 0.2, 0.0, TAU, 24, Color(0.9, 0.1, 0.1), 2.5, true)

func _gui_input(event: InputEvent) -> void:
	if not _interactive:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		var x := int(round((pos.x - MARGIN) / CELL))
		var y := int(round((pos.y - MARGIN) / CELL))
		if x < 0 or x >= GRID or y < 0 or y >= GRID:
			return
		# 仅当点击足够靠近交叉点时才算有效落子
		if pos.distance_to(_cell_to_pixel(x, y)) <= CELL * 0.5:
			cell_clicked.emit(x, y)

func _cell_to_pixel(x: int, y: int) -> Vector2:
	return Vector2(MARGIN + float(x) * CELL, MARGIN + float(y) * CELL)
