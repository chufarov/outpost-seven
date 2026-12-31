extends RefCounted
class_name EveningController
## Interactive conclusion to day 1. The departure controller owns gear slots;
## this controller adds new transaction actions and never duplicates inventory.
const REMOVE_ORDER: Array[String] = ["glove_r", "glove_l", "helmet", "portable_radio", "parka", "boot_r", "boot_l", "trousers"]
const WET: Array[String] = ["glove_r", "glove_l", "parka", "boot_r", "boot_l", "trousers"]
const JOURNAL_ID := "evening_journal"
const AURORA_SECONDS := 1.8
var game: Node
var cabin: Node
var entered := false
var stored: Array[String] = []
var drying: Array[String] = []
var journal_open := false
var journal_written := false
var radio_replied := false
var aurora_seen := false
var complete := false
var aurora_elapsed := 0.0
var journal_label: Label3D
var journal_model: Node3D

func setup(g: Node) -> void:
	game = g
	cabin = game.cabin
	# Notebook is a real Blender-authored asset; never intercept the morning map.
	journal_model = cabin.asset("evening_journal", Vector3(-3.10, .830, 1.20))
	cabin.target(JOURNAL_ID, Vector3(0, .05, -.035), .12, journal_model)
	journal_label = Label3D.new()
	journal_label.name = "JournalInk"
	journal_label.position = Vector3(0, .021, 0)
	journal_label.rotation.x = -PI / 2.0
	journal_label.pixel_size = .00037
	journal_label.font_size = 16
	journal_label.modulate = Color(.08, .11, .13)
	journal_label.outline_size = 0
	journal_model.add_child(journal_label)
	refresh()

func active() -> bool:
	return is_instance_valid(game) and game.departure != null and game.departure.gear.returned and not game.departure.riding

func inside() -> bool:
	var p: Vector3 = game.player.global_position
	return absf(p.x) < 3.95 and absf(p.z) < 2.20 and p.y > -.4 and p.y < 1.1

func next_worn() -> String:
	for k in REMOVE_ORDER:
		if game.departure.gear.slots.get(k, "") == "worn":
			return k
	return ""

func gear_finished() -> bool:
	return next_worn() == "" and game.departure.gear.held == ""

func name_of(id: String) -> String:
	return str(DepartureController.NAMES.get(id, id))

func deferred_checkpoint() -> void:
	# commit_action will finish its transaction synchronously before this call.
	game.call_deferred("request_autosave")

func tick(dt: float) -> void:
	if not active() or complete or game.paused:
		return
	if inside() and not entered:
		entered = true
		game.message("Дома. Снимите мокрую экипировку у скамьи.")
		refresh()
		deferred_checkpoint()
	if not radio_replied or aurora_seen or game.state.held != "" or inside() or game.cabin.weather.phase != 6:
		aurora_elapsed = 0.0
		return
	var p: Vector3 = game.player.global_position
	var camera: Camera3D = game.player.camera
	var forward: Vector3 = -camera.global_basis.z
	# The real winter_sky.gdshader aurora is centred towards world -Z.
	# Looking through a solid wall cannot satisfy this observation.
	if Vector2(p.x, p.z).length() > 19.0 or forward.z > -.40 or forward.y < .14 or forward.y > .76:
		aurora_elapsed = 0.0
		return
	var q := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + forward * 32.0, 1, [game.player.get_rid()])
	if not game.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		aurora_elapsed = 0.0
		return
	aurora_elapsed += dt
	if aurora_elapsed >= AURORA_SECONDS:
		aurora_seen = true
		game.say("Натан: Сегодня мы успели. Завтра снова на дежурство.", 4.0)
		refresh()
		deferred_checkpoint()

func resolve(kind: String, id: String) -> String:
	if not active():
		return ""
	# Completion is an historical record, not an inventory lock. Keep the
	# journal readable while passing all ordinary interactions back to the world.
	if complete:
		return "!Вызов озера Лун закрыт. Запись сохранена." if id == JOURNAL_ID and kind in ["interact", "primary"] else ""
	var held: String = game.departure.gear.held
	if entered and inside() and id == "gear_bench":
		if kind == "interact" and held == "" and game.state.held == "" and next_worn() != "":
			return "eve_remove"
		if kind == "place" and held in REMOVE_ORDER:
			return "eve_dry" if held in WET else "eve_store"
		if (kind == "interact" or kind == "place") and game.state.held != "":
			return "!Сначала освободите руку."
	if id == JOURNAL_ID and kind in ["interact", "primary"]:
		if not entered or not inside() or not gear_finished():
			return "!Сначала снимите экипировку и оставьте её сушиться."
		if game.state.held != "" or held != "":
			return "!Освободите руки для журнала."
		if not journal_open and kind == "interact":
			return "eve_open_journal"
		if journal_open and not journal_written and kind == "primary":
			return "eve_journal"
		if journal_written:
			return "!Запись о вызове внесена."
	if journal_written and not radio_replied and kind == "radio":
		if game.state.held != "mic":
			return "!Возьмите тангенту домашней радиостанции."
		if not inside():
			return "!Ответьте диспетчеру с домашней радиостанции."
		return "eve_radio_reply"
	if id == "sit" and kind == "interact" and aurora_seen and not complete and inside():
		return "eve_complete" if gear_finished() and game.state.held == "" else "!Освободите руки."
	# Prevent accidentally re-equipping the clothes already left drying/stowed;
	# no other morning interaction is consumed by this module.
	if id in stored and kind == "interact":
		return "!Экипировка оставлена до следующего дежурства."
	return ""

func commit(action: String, id: String) -> void:
	if not active():
		return
	var gear = game.departure.gear
	match action:
		"eve_remove":
			var k := next_worn()
			if k == "" or gear.held != "" or not inside() or game.state.held != "":
				return
			gear.held = k
			gear.slots[k] = "hand"
			gear.secured.erase(k)
			if gear.pending_secure == k:
				gear.pending_secure = ""
			game.message("Снято: " + name_of(k) + ". F — оставить у скамьи.")
		"eve_dry", "eve_store":
			var k: String = gear.held
			if k not in REMOVE_ORDER or not inside() or id != "gear_bench":
				return
			gear.held = ""
			gear.slots[k] = "rack"
			if k not in stored:
				stored.append(k)
			if k in WET and k not in drying:
				drying.append(k)
			game.message(("На сушке: " if k in WET else "Убрано: ") + name_of(k))
		"eve_open_journal":
			if not gear_finished() or not entered or not inside():
				return
			journal_open = true
			game.message("ЛКМ — внести итог вызова в журнал.")
		"eve_journal":
			if not journal_open or journal_written or not inside() or not gear_finished():
				return
			journal_written = true
			game.state.once("evening_journal_written")
			game.radio_sound.play()
			game.say("Мэй: Седьмой, группа подтвердила приём Ли. Пострадавший передан медикам. Дежурство можно закрывать. Как слышно?", 9.0)
		"eve_radio_reply":
			if not journal_written or game.state.held != "mic" or not inside():
				return
			radio_replied = true
			game.state.once("evening_radio_replied")
			game.say("Натан: Слышу хорошо. Вызов завершён, журнал заполнен. Пост Семь, конец связи.", 6.0)
			game.message("Повесьте тангенту. На улице видно северное сияние.")
		"eve_complete":
			if not aurora_seen or not radio_replied or not journal_written or not gear_finished() or not inside() or game.state.held != "":
				return
			complete = true
			game.state.once("day_one_completed")
			game.say("ПЕРВЫЙ ДЕНЬ ЗАВЕРШЁН\nВызов озера Лун закрыт. Спасатель вернулся на пост.", 10.0)
			game.message("Первый день завершён. Можно исследовать мир, переодеться или сохранить игру.")
		_:
			return
	refresh()
	deferred_checkpoint()

func hint(id: String) -> String:
	if not active():
		return ""
	if complete:
		return "Журнал · вызов закрыт" if id == JOURNAL_ID else ""
	if entered and inside() and id == "gear_bench":
		var held: String = game.departure.gear.held
		if held in REMOVE_ORDER:
			return "F   " + ("Оставить сушиться" if held in WET else "Убрать") + " · " + name_of(held)
		if held == "" and next_worn() != "":
			return "E   Снять · " + name_of(next_worn())
	if id == JOURNAL_ID:
		if not journal_open:
			return "E   Открыть журнал вызовов"
		return "ЛКМ   Внести запись" if not journal_written else "Журнал · вызов закрыт"
	if journal_written and not radio_replied and game.state.held == "mic":
		return "R   Подтвердить вечернее сообщение"
	if id == "sit" and aurora_seen and not complete:
		return "E   Завершить первый день"
	return ""

func objective() -> String:
	if not active():
		return ""
	if complete:
		return "Пост № 7 • Первый день завершён · Свободное исследование"
	if not entered:
		return "Пост № 7 • Зайдите в дом"
	if not gear_finished():
		return "Экипировка • Снимите и уберите у скамьи (" + str(REMOVE_ORDER.size() - stored.size()) + ")"
	if not journal_written:
		return "Журнал • Внесите итог спасательного вызова"
	if not radio_replied:
		return "Рация • Ответьте Мэй"
	if game.state.held == "mic":
		return "Рация • Повесьте тангенту"
	if not aurora_seen:
		return "Сияние • Выйдите у дома и посмотрите на северное небо"
	return "Дома • Подойдите к краю кровати и завершите день"

func refresh() -> void:
	if not is_instance_valid(cabin) or not is_instance_valid(journal_label):
		return
	var enabled := active()
	journal_model.visible = true
	journal_label.text = "ПОСТ № 7    ЖУРНАЛ ВЫЗОВОВ\n17:30     ОЗЕРО ЛУН     ЗАКРЫТ" if journal_written else "ПОСТ № 7    ЖУРНАЛ ВЫЗОВОВ\n__________________________"
	cabin.set_target_enabled(JOURNAL_ID, enabled and entered and (complete or gear_finished()))
	if not enabled:
		return
	if entered and not gear_finished() and not complete:
		cabin.set_target_enabled("gear_bench", true)
	for k in stored:
		if not complete:
			cabin.set_target_enabled(k, false)
		# The stored list records the evening ritual; it must not move boots
		# back to the floor while they are being held or worn during free play.
		if k in drying and k in ["boot_l","boot_r"] and game.departure.gear.slots[k] == "rack":
			cabin.objects[k].position=Vector3(3.64 if k=="boot_l" else 3.91,.027,1.66)
	if aurora_seen and not complete:
		cabin.set_target_enabled("sit", true)

func snapshot() -> Dictionary:
	return {"version": 1, "entered": entered, "stored": stored.duplicate(), "drying": drying.duplicate(), "journal_open": journal_open, "journal_written": journal_written, "radio_replied": radio_replied, "aurora_seen": aurora_seen, "complete": complete}

func restore(d: Dictionary) -> bool:
	if d.is_empty():
		entered = false;stored.clear();drying.clear();journal_open = false;journal_written = false;radio_replied = false;aurora_seen = false;complete = false;aurora_elapsed = 0.0
		refresh()
		return true
	if int(d.get("version", 0)) != 1:
		return false
	for flag in ["entered", "journal_open", "journal_written", "radio_replied", "aurora_seen", "complete"]:
		if not d.get(flag) is bool:
			return false
	if not d.get("stored") is Array or not d.get("drying") is Array:
		return false
	var new_stored: Array[String] = []
	var new_drying: Array[String] = []
	for k in d.stored:
		if not k is String or k not in REMOVE_ORDER or k in new_stored:
			return false
		new_stored.append(k)
	for k in d.drying:
		if not k is String or k not in WET or k not in new_stored or k in new_drying:
			return false
		new_drying.append(k)
	if (d.complete and not d.aurora_seen) or (d.aurora_seen and not d.radio_replied) or (d.radio_replied and not d.journal_written) or (d.journal_written and not d.journal_open) or (d.journal_open and not d.entered):
		return false
	entered = d.entered;stored = new_stored;drying = new_drying;journal_open = d.journal_open;journal_written = d.journal_written;radio_replied = d.radio_replied;aurora_seen = d.aurora_seen;complete = d.complete;aurora_elapsed = 0.0
	refresh()
	return true

## Headless integration exercise called only after the actual round-trip QA.
## qa_at drives the game's real raycast, InputEventAction and transaction path.
func qa_run(g: Node) -> void:
	g.check(active(), "evening requires successful route and dismount")
	if not active():
		return
	g.player.position = Vector3(2.35, .03, .35)
	g.player.eye.position = Vector3(0, 1.73, 0)
	for i in range(4):
		await g.get_tree().physics_frame
	g.check(entered, "enter returned home physically activates evening")
	g.check(not g.perform("primary", JOURNAL_ID), "journal gated before gear removal")
	for i in range(REMOVE_ORDER.size()):
		var k := next_worn()
		if k == "":
			break
		await g.qa_at("gear_bench", "interact", "eve_remove")
		g.check(g.departure.gear.held == k and g.departure.gear.slots[k] == "hand", "removed worn item into unique hand: " + k)
		if i == 0:
			g.save_game();g.restore_game()
			g.check(g.departure.gear.held == k and entered, "save/load while holding removed clothing")
		await g.qa_at("gear_bench", "place", "eve_dry" if k in WET else "eve_store")
		g.check(g.departure.gear.slots[k] == "rack" and g.departure.gear.held == "", "physically re-racked removed item: " + k)
	g.check(gear_finished() and stored.size() == REMOVE_ORDER.size() and drying.size() == WET.size(), "all gear removed, wet subset recorded drying")
	await g.qa_at(JOURNAL_ID, "interact", "eve_open_journal")
	await g.qa_at(JOURNAL_ID, "primary", "eve_journal")
	g.check(journal_open and journal_written and g.state.events.count("evening_journal_written") == 1, "journal recorded exactly once")
	g.check(not g.perform("radio", ""), "reply requires held radio handset")
	await g.qa_at("mic", "interact", "pick")
	await g.qa_direct("radio", "")
	g.check(radio_replied and g.state.events.count("evening_radio_replied") == 1, "evening dispatcher reply acknowledged once")
	await g.qa_at("mic_hook", "place", "place_mic")
	g.save_game();g.restore_game()
	g.check(journal_written and radio_replied and drying.size() == WET.size(), "journal and drying state survive save/load")
	g.player.position = Vector3(6, g.cabin.surface.height_at(6, -6) + .05, -6)
	g.player.eye.position = Vector3(0, 1.73, 0)
	g.player.aim_at(g.player.global_position + Vector3(0, 0, 20))
	for i in range(12):
		await g.get_tree().physics_frame
	g.check(not aurora_seen, "wrong gaze does not observe aurora")
	for i in range(150):
		g.player.aim_at(g.player.camera.global_position + Vector3(0, 8, -20))
		await g.get_tree().physics_frame
	g.check(aurora_seen, "northward elevated unobstructed evening gaze observes aurora")
	await g.qa_at("sit", "interact", "eve_complete")
	g.check(complete and g.state.events.count("day_one_completed") == 1, "first full day completed explicitly at bed")
	g.save_game();g.restore_game()
	g.check(complete and journal_written and aurora_seen, "completed day persists after load")
	var invalid := snapshot();invalid["aurora_seen"] = false
	g.check(not restore(invalid), "invalid evening chronology rejected")
	g.check(complete, "failed restore preserved completed state")
	print("OUTPOST_EVENING_QA complete=", complete, " wet=", drying.size(), " stored=", stored.size())
