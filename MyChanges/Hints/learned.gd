extends RefCounted
## MyChanges/Hints: what you have learned so far in this run of the game.
##
## Kept in a static variable, so it stays when the level is loaded again after falling in the
## water or being caught (MyChanges/Respawn reloads the whole level): nothing is taught twice.
## It is cleared only when the game is started again.
##
## Mechanic ids: walk, jump, dash, call_orb, give_orb, recall_orb, lanes, crate_orb,
## crate_lane, crate_push, plate, holder. Hints without a mechanic of their own are learned
## by walking past them: their id is "hint:" + their text.

static var _learned := {}


static func learn(id: String) -> void:
	_learned[id] = true


static func knows(id: String) -> bool:
	return _learned.has(id)
