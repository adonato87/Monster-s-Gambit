## First-run combat tips (KAN-035): what to do next, from the combat state alone.
## pick() returns {} or {id, text, focus}; focus names the control the combat screen highlights:
## "lineup", "roll", "hand", "options", "companion", "catch" or "end".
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
	if p.get("needs_coin", false):  # KAN-102
		return _h("coin", "Lucky Coin: CATCH! flips the coin. Heads makes this %d a Critical (%d%%). A card can still make it a sure catch." % [int(c.dice[0]), roundi(float(p.chance) * 100)], "catch")
	if bool(p.get("success", false)):
		# KAN-055: a hit on an Armored Monster or a boss doesn't catch it yet.
		var m := c.target()
		if m.armored_intact:
			return _h("catch", "That roll breaks its armor! It needs one more catch after this. Press CATCH! (Space).", "catch")
		if m.catches_needed > 1:
			return _h("catch", "That roll lands a hit! %d more after this to catch it. Press CATCH! (Space)." % (m.catches_needed - 1), "catch")
		return _h("catch", "That roll catches it! Press CATCH! (Space).", "catch")
	# §13: a free Prowler nudge that catches beats spending a card.
	var nudge := Companions.catching_nudge(c, c.target())
	if not nudge.is_empty():
		var who: String = Companions.slot_def(c.cfg, c.player, int(nudge.slot)).name
		return _h("companion", "Your %s can nudge a die %s1 for free, and that catches it! Press the glowing %s button." % [who, "+" if int(nudge.delta) > 0 else "−", who], "companion")
	if not c.catching_plays().is_empty():
		return _h("bend", "A glowing card makes this a sure catch! Click it, then pick CATCH.", "hand")
	if can_bend(c):
		return _h("bend", "Not a catch yet. Click a card in your hand to bend the dice, or CATCH! anyway.", "hand")
	if Companions.ready_nudge_slot(c) >= 0:
		return _h("bend", "Not a catch yet. Your Prowler can nudge a die ±1 for free, or CATCH! anyway.", "companion")
	return _h("miss", "No card in your hand can change these dice. CATCH! uses up this attempt.", "catch")

## Whether a playable (uncursed) hand card can change the current dice: Fix, reroll or nudge (KAN-055).
static func can_bend(c: Combat) -> bool:
	for card in c.piles.hand:
		for play in CardPlay.legal_plays(card, c.dice, c.cfg, int(c.mods.nudge_amount)):
			if CardPlay.needs_dice(play):
				return true
	return false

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
