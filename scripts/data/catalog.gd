class_name Catalog
extends RefCounted
## All tunable game data: commanders, unit classes, abilities. Balance numbers live here.
## The Commander never takes the field: he is the player, choosing an archetype and deciding
## which unit acts when. Durations and cooldowns are counted in rounds.
##
## Ability fields:
##   cost      AP cost              range / min_range   Chebyshev tiles
##   target    "enemy" | "ally" | "tile" | "empty" | "self"
##   radius    area size (1 = 3x3)  affects   "enemies" | "allies" | "all" (who an area hits)
##   kind      "melee" | "ranged" | "spell"  (cover only stops "ranged"; fog stops non-melee)
##   school    "physical" | "fire" | "arcane" | "radiant" | "nature"
##   damage / heal / shield / status + status_turns / effect / zone + duration / terrain / cooldown
##   pierce    ignores armor        fx   "melee" | "bolt" | "none"
##   basic     a plain attack: no cooldown. Every other ability has a cooldown of at least
##             MIN_COOLDOWN, so it can't be used on the unit's next activation.
##   charges   hard limit on uses per battle (healing)
##   quick     doesn't use up the unit's one ability per activation
##   sneak     bonus damage when the attacker is Hidden or another ally stands next to the target
##
## Unit fields: move = Movement Points per round; stride = tiles walked per point (default 1).

## Cooldowns count rounds and tick at the start of each round: 2 = skip the next round.
const MIN_COOLDOWN := 2
const MAX_WOLVES := 2  # per side, at any one time
## Rounds a ranger needs after disengaging before it can do so again.
const DISENGAGE_COOLDOWN := 2

const ARCHETYPES := {
	"marshal": {"name": "Swift Marshal",
		"desc": "+1 Movement for every unit. Charge: melee attacks deal +2 after moving 3+ tiles this activation.",
		"speed_bonus": 1, "charge_bonus": 2},
	"archmage": {"name": "Archmage Regent", "desc": "+1 Action Point for every unit and +1 range on all spells.",
		"ap_bonus": 1, "spell_range": 1},
	"ember": {"name": "Ember Lord", "desc": "Burning blades: fire damage is +2 and melee attacks deal +1.",
		"fire_bonus": 2, "melee_bonus": 1},
	"tactician": {"name": "Grand Tactician",
		"desc": "Flanking: when another of your units is within 2 tiles of the target, melee attacks deal +2 and ranged attacks and spells +1.",
		"flank_melee": 2, "flank_ranged": 1, "flank_range": 2},
	"warden": {"name": "Iron Warden", "desc": "Shield wall: your units gain +1 Armor while next to another of your units.",
		"armor_bonus": 1},
}

const UNITS := {
	"paladin": {"name": "Paladin", "hp": 22, "armor": 2, "move": 3, "color": Color(0.95, 0.95, 0.85),
		"abilities": ["strike", "smite", "shield_of_faith"], "traits": ["aura"]},
	"wizard": {"name": "Wizard", "hp": 15, "armor": 1, "move": 3, "color": Color(0.4, 0.3, 0.95),
		"abilities": ["magic_missile", "fireball", "arcane_shield", "teleport"]},
	"rogue": {"name": "Rogue", "hp": 16, "armor": 1, "move": 4, "stride": 2, "pace": 1.0, "color": Color(0.35, 0.3, 0.4),
		"abilities": ["stab", "sneak_attack", "vanish"], "traits": ["fleet", "tumble"]},
	"ranger": {"name": "Ranger", "hp": 14, "armor": 0, "move": 6, "pace": 1.3, "color": Color(0.2, 0.55, 0.2),
		"abilities": ["shoot", "volley", "fog_cloud"], "traits": ["disengage"]},
	"druid": {"name": "Druid", "hp": 16, "armor": 1, "move": 4, "color": Color(0.55, 0.38, 0.18),
		"abilities": ["thorn_lash", "entangle", "summon_wolves"]},
	"wolf": {"name": "Wolf", "hp": 6, "armor": 0, "move": 5, "color": Color(0.55, 0.55, 0.55),
		"abilities": ["bite"], "summon": true},
}

const TRAITS := {
	"aura": "Aura of Protection: allies within 1 tile take 1 less damage.",
	"disengage": "Disengage: steps away when an enemy moves next to it, then needs 2 rounds to recover.",
	"fleet": "Fleet-footed: walks 2 tiles for every Movement Point.",
	"tumble": "Tumble: can move through enemies.",
}

const STATUS_NAMES := {
	"hidden": "Hidden",
	"rooted": "Rooted",
	"faith": "Shield of Faith",
}

const ABILITIES := {
	# --- Martial ---
	"strike": {"name": "Strike", "cost": 1, "range": 1, "target": "enemy", "kind": "melee",
		"damage": 4, "basic": true, "fx": "melee", "desc": "A solid weapon blow."},
	"bite": {"name": "Bite", "cost": 1, "range": 1, "target": "enemy", "kind": "melee",
		"damage": 3, "basic": true, "fx": "melee", "desc": "Savage jaws."},
	# --- Paladin ---
	"smite": {"name": "Divine Smite", "cost": 3, "range": 1, "target": "enemy", "kind": "melee",
		"school": "radiant", "damage": 7, "cooldown": 2, "fx": "melee",
		"desc": "Pour holy light through your blade. 7 radiant damage."},
	"shield_of_faith": {"name": "Shield of Faith", "cost": 2, "range": 3, "target": "ally",
		"status": "faith", "status_turns": 2, "cooldown": 2, "fx": "none",
		"desc": "+2 Armor to yourself or an ally within 3 tiles until the end of next round."},
	# --- Wizard ---
	"magic_missile": {"name": "Magic Missile", "cost": 1, "range": 6, "target": "enemy", "kind": "spell",
		"school": "arcane", "damage": 3, "pierce": true, "basic": true, "fx": "bolt",
		"desc": "Unerring darts of force. Ignores armor and cover."},
	"fireball": {"name": "Fireball", "cost": 3, "range": 5, "min_range": 2, "target": "tile", "radius": 1,
		"affects": "all", "kind": "spell", "school": "fire", "damage": 5, "terrain": "fire",
		"cooldown": 2, "fx": "bolt",
		"desc": "5 fire damage in a 3x3 blast. Hits allies too! Ignites forests, melts ice."},
	"arcane_shield": {"name": "Arcane Shield", "cost": 2, "range": 4, "target": "ally", "shield": 6,
		"fx": "none", "desc": "Ward an ally: absorbs the next 6 damage."},
	"teleport": {"name": "Teleport", "cost": 3, "range": 6, "target": "empty", "effect": "teleport",
		"cooldown": 3, "fx": "none", "desc": "Blink to any open tile within 6."},
	# --- Rogue ---
	"stab": {"name": "Stab", "cost": 1, "range": 1, "target": "enemy", "kind": "melee",
		"damage": 4, "basic": true, "fx": "melee", "desc": "A quick thrust. 4 damage."},
	"sneak_attack": {"name": "Sneak Attack", "cost": 2, "range": 1, "target": "enemy", "kind": "melee",
		"damage": 4, "sneak": 4, "cooldown": 2, "fx": "melee",
		"desc": "4 damage, +4 if you are Hidden or another of your units is next to the target."},
	"vanish": {"name": "Vanish", "cost": 1, "range": 0, "target": "self", "affects": "allies",
		"status": "hidden", "status_turns": 2, "cooldown": 3, "quick": true, "needs_cover": true, "fx": "none",
		"desc": "Quick: can be used as well as an attack. Only in a forest or next to cover (trees, rocks, walls). Hidden until the end of next round: enemies can't target you at all. Attacking or taking damage reveals you."},
	# --- Ranger ---
	"shoot": {"name": "Shoot", "cost": 1, "range": 6, "min_range": 2, "target": "enemy", "kind": "ranged",
		"damage": 3, "basic": true, "fx": "bolt", "desc": "Loose an arrow. Range 2-6 (+1 from high ground)."},
	"volley": {"name": "Volley", "cost": 3, "range": 6, "min_range": 2, "target": "tile", "radius": 1,
		"kind": "ranged", "damage": 3, "cooldown": 2, "fx": "bolt",
		"desc": "Rain arrows on a 3x3 area: 3 damage to every enemy inside."},
	"fog_cloud": {"name": "Fog Cloud", "cost": 2, "range": 5, "target": "tile", "radius": 1,
		"effect": "zone", "zone": "fog", "duration": 2, "cooldown": 3, "fx": "none",
		"desc": "Thick fog on a 3x3 area for 2 rounds: units inside can't be targeted from more than 1 tile away."},
	# --- Druid ---
	"thorn_lash": {"name": "Thorn Lash", "cost": 1, "range": 5, "target": "enemy", "kind": "spell",
		"school": "nature", "damage": 3, "basic": true, "fx": "bolt", "desc": "A whip of thorns. 3 damage."},
	"entangle": {"name": "Entangle", "cost": 2, "range": 4, "target": "tile", "radius": 1,
		"kind": "spell", "school": "nature", "damage": 2, "status": "rooted", "status_turns": 1, "cooldown": 2, "fx": "none",
		"desc": "Grasping thorny vines: 2 damage to enemies in a 3x3 area. During their next activation they must spend 1 Action Point to tear free before they can walk."},
	"summon_wolves": {"name": "Summon Wolves", "cost": 3, "range": 0, "target": "self",
		"effect": "summon", "cooldown": 4, "fx": "none",
		"desc": "Call wolves to adjacent tiles until you have 2. They activate from next round. Summons don't count as troops."},
}
