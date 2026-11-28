class_name Loadout extends RefCounted

const CATALOG = [preload("res://game/combat/weapons/carbine.tres"), preload("res://game/combat/weapons/eagle.tres"), preload("res://game/combat/weapons/sidearm.tres")]
var slots := [0, 1]
var rounds := [0, 0]
var active := 0
var cooldown := 0.0
var reloading := 0.0

func reset(first: int, second: int):
	slots = [clampi(first, 0, CATALOG.size()-1), clampi(second, 0, CATALOG.size()-1)]
	rounds = [CATALOG[slots[0]].magazine, CATALOG[slots[1]].magazine]
	active = 0
	cooldown = 0.0
	reloading = 0.0

func weapon() -> WeaponSpec:
	return CATALOG[slots[active]] if active >= 0 else null

func select(slot: int, hands: int):
	if slot != active and slot in [0, 1] and CATALOG[slots[slot]].hands <= hands:
		active = slot
		reloading = 0.0
		cooldown = maxf(cooldown, 0.18)

func restrict(hands: int):
	if active >= 0 and weapon().hands > hands:
		active = -1
		reloading = 0.0
		select(0, hands)
		if active < 0:
			select(1, hands)

func tick(dt: float):
	cooldown = maxf(0, cooldown - dt)
	if reloading > 0:
		reloading = maxf(0, reloading - dt)
		if reloading == 0 and active >= 0:
			rounds[active] = weapon().magazine

func reload():
	if active >= 0 and reloading <= 0 and rounds[active] < weapon().magazine:
		reloading = weapon().reload_time

func fire() -> bool:
	if active < 0 or cooldown > 0 or reloading > 0:
		return false
	if rounds[active] <= 0:
		reload()
		return false
	rounds[active] -= 1
	cooldown = weapon().interval
	return true
