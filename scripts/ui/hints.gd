## First-run combat tips (KAN-035): what to do next, from the combat state alone.
## pick() returns {} or {id, text, focus}; focus names the control the combat screen highlights:
## "lineup", "roll", "hand", "options", "catch" or "end".
class_name Hints
extends RefCounted

static func pick(c: Combat, card_selected := false) -> Dictionary:
	if c == null or c.phase != Combat.Phase.ACTION:
		return {}
	if card_selected:
		return _h("options", "Choose how to use the card: Fix sets a die to its rank, or use its suit power.", "options")
	if c.attempts_left <= 0 and not c.has_roll():
		return _h("end", "No catches left. End Turn: every Monster still standing hits you for its ⚔ number.", "end")
	if c.target() == null:
		return _h("target", "Click a Monster to target it. Its number is what your dice must add up to.", "lineup")
	if not c.has_roll():
		return _h("roll", "Roll 1 die or 2 dice. Hover a button to see your chance to catch.", "roll")
	var p := c.preview()
	if p.get("needs_confirm", false) and not p.success:
		return _h("confirm", "This Critical needs a second 6 (1 in 6). CATCH! rolls for it.", "catch")
	if bool(p.get("success", false)):
		return _h("catch", "That roll catches it! Press CATCH! (Space).", "catch")
	if not c.piles.hand.is_empty():
		return _h("bend", "Not a catch yet. Click a card in your hand to bend the dice, or CATCH! anyway.", "hand")
	return _h("miss", "No cards left to help. CATCH! uses up this attempt.", "catch")

static func _h(id: String, text: String, focus: String) -> Dictionary:
	return {"id": id, "text": text, "focus": focus}

static func enabled() -> bool:
	return bool(Settings.get_value("hints"))

## Called when a fight is won; tips switch themselves off after Settings.HINT_WINS wins.
static func record_win() -> void:
	if not enabled():
		return
	var wins := int(Settings.get_value("hint_wins")) + 1
	Settings.set_value("hint_wins", wins)
	if wins >= Settings.HINT_WINS:
		Settings.set_value("hints", false)
	Settings.save_settings()

static func hide_for_good() -> void:
	Settings.set_value("hints", false)
	Settings.save_settings()
