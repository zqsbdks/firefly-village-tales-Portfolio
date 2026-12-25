extends Resource
## 路线 A 招式动作曲线组（Godot 原生 Curve 资源，可在编辑器 Inspector 中直接拖动调节奏与顿挫）。

@export var length: float = 0.9
@export var strike_at: float = 0.33

@export_group("躯干运动")
@export var lunge_y: Curve ## 前后位移（正 = 后坐蓄力，负 = 前扑突进，单位骨架像素）
@export var body_lift: Curve ## 抬升/伏低（0 = 贴地，正 = 挺身抬高，负 = 伏低）
@export var squash_x: Curve ## 保体积挤压拉伸（正 = 横压蓄力/撞击压扁，负 = 冲刺纵拉）
@export var body_twist: Curve ## 身体左右扭转（弧度）

@export_group("头颚与辅助部位")
@export var head_yaw: Curve ## 头部独立领先转角（弧度）
@export var head_thrust: Curve ## 头部前后探出（负 = 前探，正 = 缩回，骨架像素）
@export var jaw_left: Curve ## 左大颚角度（度：负 = 张开，正 = 夹紧）
@export var jaw_right: Curve ## 右大颚角度（度：与左颚错相）
@export var leg_brace: Curve ## 六足发力（-1 = 蹲伏蓄力，0 = 站姿，+1 = 后足蹬直前足抓举）
@export var wing_flare: Curve ## 鞘翅微掀（0 = 合拢，0.12～0.14 = 发力微弹）
@export var antenna_pitch: Curve ## 触角偏角（度：负 = 前指紧绷，正 = 后甩）

@export_group("2.5D 立体透视与接地 IK")
@export var pitch_deg: Curve ## 俯仰角（度：负 = 低头铲地，正 = 立体挺身抬举）
@export var roll_deg: Curve ## 侧倾角（度：左右立体滚转压倾）
@export var front_leg_lift: Curve ## 前足离地比例（0 = 踩死地面，1 = 离地高举抓空）


static func sample(curve: Curve, u: float, fallback: float = 0.0) -> float:
	if curve == null:
		return fallback
	return curve.sample(clampf(u, 0.0, 1.0))
