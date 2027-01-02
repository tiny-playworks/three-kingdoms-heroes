extends RefCounted

# Victory rewards stay with the authored story handler. Permission to retreat
# before a loss is separate from what a defeat is allowed to do.
const MODES := {
	"wild":"wild", "story":"required_win", "tutorial":"sparring",
	"stele_trial":"sparring", "skirmish":"sparring",
	"xuchang_granary":"required_win", "xuchang_tuntian":"required_win",
	"nanyang_pursuit":"required_win", "bowang_rescue":"required_win",
	"chaisang_dock":"required_win", "chaisang_lumeng_rescue":"required_win"
}
# Only an authored event id in this table may opt into a loss continuation.
# Existing victories and recruitment receipts are never valid loss flags.
const BRANCHES := {}

static func contract(config: Dictionary, events := BRANCHES) -> Dictionary:
	var mode := String(config.get("mode","story"))
	var event := String(config.get("event_id",""))
	var branch: Dictionary = events.get(event,{})
	if mode=="story" and not event.is_empty() and branch.get("scene","")==config.get("return_scene") and branch.get("position") is Vector2 and int(branch.get("cost",-1))>=0 and not String(branch.get("line","")).is_empty():
		return {"type":"story_branch","branch":branch,"flag":"battle_loss."+event}
	return {"type":MODES.get(mode,"required_win")}

static func conclude_loss(rule: Dictionary, state) -> bool:
	if rule.type!="story_branch" or state.world_flags.has(rule.flag):
		return false
	state.gold = maxi(0,state.gold-int(rule.branch.cost))
	state.world_flags[rule.flag] = true
	return true

const BREAKOUT := ["nanyang_pursuit","bowang_rescue","chaisang_lumeng_rescue"]

# A breakthrough still requires defeating the captain. Finishing an action
# on the far side can rout the remaining troops. Wiping out both teams fails.
static func result(roster: Array, mode := "") -> String:
	var breached := false
	var captain_down := false
	for unit in roster:
		if unit.team=="enemy" and unit.get("ai_role")=="boss" and not unit.alive:
			captain_down = true
		if unit.team=="ally" and unit.alive and unit.cell.x>=6:
			breached = true
	var allies := false
	var enemies := false
	for u in roster:
		if u.alive:
			if u.team=="ally":
				allies = true
			else:
				enemies = true
	if not allies:
		return "defeat"
	if mode in BREAKOUT and captain_down and breached:
		return "victory"
	return "victory" if not enemies else ""
