class_name Injury extends RefCounted

const LIMIT = {"head":10.0, "torso":120.0, "arm_l":70.0, "arm_r":70.0, "leg_l":85.0, "leg_r":85.0}
const MULTIPLIER = {"head":4.0, "torso":1.0, "arm_l":0.55, "arm_r":0.55, "leg_l":0.7, "leg_r":0.7}
var hp := 100.0
var integrity := LIMIT.duplicate()

func reset():
	hp = 100.0
	integrity = LIMIT.duplicate()

func strike(part: String, spec: WeaponSpec) -> bool:
	if hp <= 0 or integrity.get(part, 0.0) <= 0:
		return false
	hp = maxf(0, hp - spec.hp_damage * MULTIPLIER[part])
	integrity[part] = maxf(0, integrity[part] - spec.destruction)
	if integrity[part] <= 0 and part in ["head", "torso"]:
		hp = 0
	return integrity[part] <= 0

func hands() -> int:
	return int(integrity.arm_l > 0) + int(integrity.arm_r > 0)

func speed(sprint: bool) -> float:
	var legs := int(integrity.leg_l > 0) + int(integrity.leg_r > 0)
	if legs < 2:
		return 2.6 if legs == 1 else 1.0
	return 8.3 if sprint else 5.25
