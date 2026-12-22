extends RefCounted
## One monster attack: what the monster shows and the four choices.
## Plain data. In C++ this is a struct.

## How the attack is shown (see the grade table in the plan, section 05).
enum Kind {
	ONE_DIE,        ## Acorn: one die, match its count.
	TWO_DICE,       ## Sprout: two dice (or three or four, Level 1), the total.
	DIE_AND_TARGET, ## Sapling: a die and a target, the missing number.
	MOVE_AND_SLIP,  ## Oak: a move die and a red slip die, the difference.
	PLUS_MINUS,     ## Level 2 ramp sheet: green dice added, the last (red) die taken away.
	FACT,           ## Multiplication, missing factor or exact division.
}

var fact := {}
var grade: int
var kind: int
## The dice the monster swings with. Oak: [move, slip]. PLUS_MINUS: the
## green dice, then the red one.
var dice: Array[int] = []
## Sapling only: the number the die must reach. 0 otherwise.
var target: int = 0
var answer: int
## The level's fight top (answers and choices at most this), 0 = the grade's own.
var top: int = 0
## Four values in display order. Exactly one equals answer.
var choices: Array[int] = []
var answer_index: int


func is_right(index: int) -> bool:
	return index == answer_index


func to_dict() -> Dictionary:
	var out := {
		"grade": grade,
		"kind": kind,
		"dice": dice.duplicate(),
		"target": target,
		"answer": answer,
		"choices": choices.duplicate(),
		"answer_index": answer_index,
	}
	if not fact.is_empty():
		out["fact"] = fact.duplicate(true)
	return out
