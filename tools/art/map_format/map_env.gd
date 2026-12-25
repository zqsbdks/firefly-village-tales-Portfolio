extends RefCounted
## 地图上会动的东西共用的环境（2026-11-13，用户要地图上能动的东西多一点）：现在几点、什么天气、风多大、玩家在哪、要不要减少动态效果。
## 只放静态变量，ui/clear_farm/farm.gd 每帧写进来，house_fx.gd、map_ambience.gd 这些画东西的节点读；不碰存档和结算。
## 没进游戏时（地图预览、工具）用下面的默认值：早上七点、晴天、平常风。

## 一天里的第几分钟（360 = 早上六点）。
static var minute := 420
## 今天的天气（sun、rain、storm、wind、snow……同 state.weather）。
static var weather := "sun"
## 风力：平时 1，大风天 3（同全局着色器参数 wind_strength）。
static var wind := 1.0
## 设置里的“减少动态效果”：开着时只留慢慢变化的光，不冒新的烟、飞虫、花瓣，转的、摆的都停住。
static var reduced := false
## 玩家在地图上的位置（小鸟见人飞走、草被人碰到晃一下用）；不在这张图上时是 INF。
static var player := Vector2.INF
## 现在的季节（spring、summer、autumn、winter）。
static var season := "spring"
## 第几天（从 1 起，算星期几和节日；打烊部件跟店铺休息日用）。0 = 不知道，只看营业时间。
static var day := 0
## 店主在不在柜台（参数店铺编号，返回 bool）；没接算在。打烊部件关门时店主出来站一下用。
## 2026-11-17：农场画面原来接到 game_session 的 _keeper_here，每秒一查会让村民缓存整套重建，帧耗时测试超标，撤了；要接得用村民画面已算好的位置。
static var keeper_check := Callable()


static func raining() -> bool:
	return weather in ["rain", "storm", "thunder"]


## 烟只在做饭的时候冒：早饭六点到九点、晚饭五点到八点。
static func cooking() -> bool:
	return (minute >= 360 and minute < 540) or (minute >= 1020 and minute < 1200)


## 天黑了没有（傍晚六点半以后、早上五点半以前），灯笼、窗户这时亮。
static func dark() -> bool:
	return minute >= 1110 or minute < 330
