extends SceneTree
## NPC 名册（内容接入阶段②）：56 名原 NPC 的身份、家庭、可婚名单与事件/心愿 ID 和资料一致。
const Roster = preload("res://runtime/npc_roster.gd")
var checks = 0
var failures = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func test_roster() -> void:
	var d = Roster.data()
	check(Roster.validate(d) == "", "roster validates")
	check(d.people.size() == 56 and d.households.size() == 21 and d.romance_edges.size() == 5, "56 people, 21 households, 5 ambiguous pairs")
	var candidates = Roster.ids().filter(func(id): return Roster.romanceable(id))
	check(candidates.size() == 18, "18 marriage candidates")
	check(candidates.filter(func(id): return Roster.person(id).name in ["朝仓直央","黑川铃音","久野朔"]).size() == 3, "named candidates present")
	for minor in ["npc.matsubara_yota", "npc.hanai_yu", "npc.kashiwagi_suzu", "npc.hamano_konagi", "npc.hayase_itsuki", "npc.nomura_momo"]:
		check(not Roster.person(minor).adult and not Roster.romanceable(minor), "minors never romanceable: " + minor)
	check(not Roster.romanceable("npc.oribe_anzu") and not Roster.romanceable("npc.urata_minoru"), "anzu and minoru are not candidates")
	check(Roster.event_ids("npc.kurokawa_suzune").size() == 10 and Roster.event_ids("npc.fujino_sohei").size() == 5, "event counts by route")
	check(Roster.wish_ids("npc.kurokawa_suzune")[-1] == "npc.kurokawa_suzune.wish_19" and Roster.wish_ids("npc.fujino_sohei")[-1] == "npc.fujino_sohei.wish_09", "wish ids by route")
	check(d.event_ids.size() == 370 and d.wish_ids.size() == 370, "370 events and 370 wishes")
	check(Roster.retired("mayor").role_successor == "npc.fujino_sohei" and Roster.retired("maiden").role_successor == "npc.kuze_kozumi", "retired placeholders point to role successors")
	var broken = d.duplicate(true)
	broken.people[0].marriage_candidate = true; broken.people[0].adult = false; broken.people[0].life_stage = "儿童"
	check(Roster.validate(broken).begins_with("minor_candidate"), "a minor candidate is rejected")
	broken = d.duplicate(true)
	broken.wish_ids.pop_back()
	check(Roster.validate(broken) == "wish_ids", "missing wish ids are rejected")

func _initialize() -> void:
	test_roster()
	print("NPC roster: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
