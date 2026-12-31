extends RefCounted
## Read-only narrative goal selection. Context hints, optional routines and
## vehicle information are intentionally NOT main story objectives.

static func inside_cabin(game:Node)->bool:
	if game.departure.riding:return false
	var p:Vector3=game.player.global_position
	return absf(p.x)<4.2 and absf(p.z)<2.4 and p.y>-.4 and p.y<1.6

static func mission_text(game:Node)->String:
	var s:MorningState=game.state
	var d:DepartureController=game.departure
	var gear:OutpostEquipment=d.gear
	if s.bed<4 and not d.riding:
		return ["Утро на посту • Выключите будильник или встаньте", "Утро на посту • Откиньте одеяло или встаньте", "Утро на посту • Сядьте или встаньте", "Утро на посту • Встаньте"][clampi(s.bed,0,3)]
	if s.support_requested:
		if gear.returned:
			if d.riding:return "Пост № 7 • Свободная поездка" if game.evening.complete else "Пост № 7 • Остановитесь и завершите дежурство в доме"
			var end_of_day:String=game.evening.objective()
			if end_of_day!="":return end_of_day
		if gear.arrived:
			if d.riding:
				return "Пост № 7 • Возвращайтесь домой" if game.rescue.can_return() else "Озеро Лун • Остановитесь и продолжите спасение на берегу"
			var rescue_goal:String=game.rescue.objective()
			if rescue_goal!="":return rescue_goal
		# An incident can start during a free ride. The new rescue trip still
		# requires the kit on the vehicle: don't tell players to leave it behind.
		if not gear.ready_to_ride():
			if d.riding:return "Выезд • Остановитесь и подготовьте спасательное снаряжение"
			if gear.pending_secure!="":return "Выезд • Закрепите "+str(DepartureController.NAMES.get(gear.pending_secure,gear.pending_secure))
			if gear.held in OutpostEquipment.WEAR:return "Выезд • Наденьте "+str(DepartureController.NAMES.get(gear.held,gear.held))
			if gear.held in OutpostEquipment.PACK:return "Выезд • Уложите в сумку "+str(DepartureController.NAMES.get(gear.held,gear.held))
			if gear.held=="bag":return "Выезд • Установите сумку на багажник"
			if gear.missing()=="":return "Выезд • Освободите руки и подготовьте снаряжение"
			return "Выезд • "+str(DepartureController.NAMES.get(gear.missing(),gear.missing()))
		if d.riding:
			if d.nav_progress>=game.cabin.surface.length-85.:return "Озеро Лун • Остановитесь и слезьте у берега"
			return "Озеро Лун • Доберитесь до старого спуска"
		if not gear.dash_cleared:return "Выезд • Очистите приборную панель снегохода"
		return "Выезд • Сядьте на снегоход и направляйтесь к озеру Лун"
	# Dispatch must take precedence even with lights off and coffee untouched.
	if s.call_ack:
		if s.map_marked:return "Вызов • Запросите спасательную группу по рации"
		return "Вызов • Остановитесь и отметьте старый спуск на карте" if d.riding else "Вызов • Отметьте старый спуск на карте"
	if s.call_emitted:return "Вызов • Ответьте диспетчеру по рации"
	if s.call_pending:return "Входящий вызов • Ожидайте сообщение диспетчера"
	if d.riding:return "Дежурство • Свободная поездка до вызова"
	return "Дежурство • Свободное время до вызова"

static func routine_text(game:Node)->String:
	var s:MorningState=game.state
	if s.bed<4 or s.support_requested or s.call_ack or s.call_emitted or s.call_pending or not inside_cabin(game):return ""
	# Coffee is always a choice; lamp switches have only a proximity hint.
	# Follow the committed coffee state, including work done out of order.
	if s.sips>0:return ""
	if s.coffee_level>.001 and (not s.brew_started or s.brew_progress>=1.):return "Сделайте глоток" if s.held=="mug" else "Возьмите кружку и сделайте глоток"
	if s.brew_started:
		if s.brew_progress<1.:return "Кофе готовится"
		return "Сделайте глоток" if s.held=="mug" else "Возьмите кружку и сделайте глоток"
	if s.slots.mug!="plate":return "Поставьте кружку под носик"
	if not s.filter_in:return "Подготовьте держатель и бумажный фильтр"
	if not s.grounds_in:return "Добавьте молотый кофе в фильтр"
	if s.slots.holder!="brewer":return "Вставьте держатель в кофеварку"
	if s.water<.99:return "Откройте бак и налейте воду из кувшина"
	if s.lid_open:return "Закройте крышку бака"
	return "Включите кофеварку"

static func vehicle_status(game:Node)->String:
	var sled:OutpostSnowmobile=game.cabin.sled
	var engine:="Двигатель работает" if sled.engine_on else "Двигатель выключен"
	var brake:="  •  Стояночный тормоз" if sled.parking else ""
	return "NR-700  •  %d км/ч  •  %s%s%s"%[roundi(absf(sled.speed_ms)*3.6),engine,brake,"  •  Задний ход" if sled.reverse else ""]
