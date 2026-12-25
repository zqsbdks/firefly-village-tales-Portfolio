extends RefCounted
## 虫子画风（用户 2026-11-12 定：所有虫做写实、可爱两版，怕虫的玩家可以换成可爱版）。
## 玩家的选择存在设置 insect_look（""=还没选、"real" 写实、"cute" 可爱），换了立刻生效。
## 画虫的地方用 InsectLook.cute() 决定用哪一版图；要在换的时候马上重画的，InsectLook.listen(回调) 登记，回调收到新画风（"real" / "cute"）。
## 可爱版的图和取图规则由虫子会话做（2026-11-12），这里只管“现在是哪一版”和通知。

## 可爱版暂停（2026-11-22 主管定）：100 种里只有 20 种有可爱图，先关掉“怕虫可换可爱版”的提醒窗和设置页开关，画面一律写实；
## 可爱版的数据、图、取图规则都留着，画全了把 enabled 改回 true 就重新打开。测试要试可爱版时临时设 true。
static var enabled := false
static var look := "real"
static var _listeners: Array[Callable] = []


static func cute() -> bool:
	return look == "cute"


## 换画风（设置页、第一次进游戏的提醒窗调；没选过的 "" 按写实算）。
static func set_look(value: String) -> void:
	var next := "cute" if value == "cute" and enabled else "real"
	if next == look: return
	look = next
	for callback in _listeners.duplicate():
		if callback.is_valid(): callback.call(next)
		else: _listeners.erase(callback)


static func listen(callback: Callable) -> void:
	if not _listeners.has(callback): _listeners.append(callback)


static func unlisten(callback: Callable) -> void:
	_listeners.erase(callback)
