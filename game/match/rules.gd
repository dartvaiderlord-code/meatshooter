class_name Deathmatch extends RefCounted

const FRAGS := 15
const DURATION := 300.0
const BREAK := 8.0
var remaining := DURATION
var intermission := 0.0
var winner := ""

func reset():
	remaining = DURATION
	intermission = 0.0
	winner = ""

func tick(dt: float, fighters: Dictionary) -> bool:
	if winner != "":
		intermission -= dt
		return intermission <= 0
	remaining = maxf(0,remaining-dt)
	var leaders: Array[String] = []
	var best := -1
	for f: Fighter in fighters.values():
		if f.kills > best:
			best = f.kills
			leaders.clear()
		if f.kills == best:
			leaders.append(f.callsign)
	if remaining <= 0 or best >= FRAGS:
		winner = leaders[0] if leaders.size()==1 else "Ничья"
		intermission = BREAK
	return false
