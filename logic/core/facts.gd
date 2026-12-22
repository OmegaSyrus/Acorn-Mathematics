## A fact is a rectangle of groups × face dots. Only the two sides fit
## on dice. The total is always a numeral, even when dividing by a die.
extends RefCounted

## Fenrir opens with a related pair before mixing in other divisors.
const RELATED := [[4, 6], [6, 4], [3, 6], [5, 4], [3, 5]]


## For a crossing the layout has already fixed the answer. Filter by it
## before drawing so every saved distance is achievable without retries.
static func pairs(spec: Dictionary, answer := 0) -> Array:
	var out := []
	for groups in range(spec.groups[0], spec.groups[1] + 1):
		for face in range(1, 7):
			var total: int = groups * face
			if total > spec.limit:
				break
			if answer == 0 or answer == (total if spec.op == "mul" else face):
				out.append([groups, face])
	return out


static func draw(spec: Dictionary, rng, answer := 0, swing := 0) -> Dictionary:
	# Level 10 practises both directions. Finish a related sequence
	# before alternating, including on the first exchange after a retry.
	var start := RELATED.size() if spec.get("related", false) else 0
	if spec.get("alternate", false) and swing >= start and (swing - start) % 2 == (0 if start else 1):
		spec = spec.duplicate()
		spec.op = "mul"
	var pair: Array
	if spec.get("related", false) and swing < RELATED.size():
		pair = RELATED[swing]
	else:
		var pool := pairs(spec, answer)
		pair = pool[rng.randi_range(0, pool.size() - 1)]
	var groups: int = pair[0]
	var face: int = pair[1]
	if spec.get("swap", false) and rng.randi_range(0, 1) == 1:
		groups = pair[1]
		face = pair[0]
	return {"op": spec.op, "groups": groups, "face": face, "total": groups * face,
			"dots": spec.get("dots", false), "equal": spec.get("equal", false),
			"dice": [groups, face] if spec.op == "mul" else [groups],
			"answer": groups * face if spec.op == "mul" else face}


## The three positions in the equation, shared by the tray and play log.
static func terms(p: Dictionary, reveal := false) -> Array:
	var unknown := str(p.answer) if reveal else "?"
	match p.op:
		"div":
			return [str(p.total), "÷", str(p.groups), "=", unknown]
		"factor":
			return [str(p.groups), "×", unknown, "=", str(p.total)]
	return [str(p.groups), "×", str(p.face), "=", unknown]
