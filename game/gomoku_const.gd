class_name GomokuConst
## 五子棋常量与通用工具。

const GRID := 15
const EMPTY := 0
const BLACK := 1
const WHITE := 2

static func color_name(color: int) -> String:
	return "黑棋" if color == BLACK else "白棋"

static func opponent(color: int) -> int:
	return WHITE if color == BLACK else BLACK
