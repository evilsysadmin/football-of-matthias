extends RefCounted

# The existing manager journal continues to own the original 54 profiles
# (nine per club). This Godot-only optional 4-3-3 adds three NEW players
# per club without presenting an unversioned manager roster migration.
const ROSTER_PATH := "res://data/scouting_rosters_v1.json"
# Separate Godot presentation extension: manager's canonical 54 profiles
# remain byte-for-byte identical. Transfer-aware roster writes can later
# migrate this identity-keyed property through an explicit contract.
const SHIRT_NUMBERS_PATH := "res://data/shirt_numbers_v1.json"
const QUICK_MATCH_CLUBS := ["fc-matthias", "real-enroque"]
const FIVE_ROLES := ["POR", "DEF", "MED", "MED", "DEL"]
const ELEVEN_ROLES := ["POR", "DEF", "DEF", "DEF", "DEF", "MED", "MED", "MED", "DEL", "DEL", "DEL"]
const ATTRIBUTES := ["pace", "stamina", "technique", "passing", "shooting", "tackling", "keeping"]
# Authored fictional BASE ratings, derived from each player's established
# character bio, not from live performance or a hidden progression score.
# This quick-match extension is keyed by stable identity like shirt numbers.
# Do not change the byte-pinned manager roster until its versioned migration.
const BASE_VISION_BY_PLAYER_ID := {
	# fc-matthias
	"fc-matthias-por-1": 76,
	"fc-matthias-def-1": 83,
	"fc-matthias-med-1": 93,
	"fc-matthias-med-2": 78,
	"fc-matthias-del-1": 65,
	"fc-matthias-por-2": 77,
	"fc-matthias-def-2": 61,
	"fc-matthias-med-3": 89,
	"fc-matthias-del-2": 81,
	"fc-matthias-def-3": 80,
	"fc-matthias-def-4": 70,
	"fc-matthias-del-3": 76,
	# real-enroque
	"real-enroque-por-1": 80,
	"real-enroque-def-1": 84,
	"real-enroque-med-1": 91,
	"real-enroque-med-2": 86,
	"real-enroque-del-1": 88,
	"real-enroque-por-2": 68,
	"real-enroque-def-2": 89,
	"real-enroque-med-3": 90,
	"real-enroque-del-2": 53,
	"real-enroque-def-3": 78,
	"real-enroque-def-4": 87,
	"real-enroque-del-3": 74,
	# atletico-torreon
	"atletico-torreon-por-1": 73,
	"atletico-torreon-def-1": 76,
	"atletico-torreon-med-1": 83,
	"atletico-torreon-med-2": 74,
	"atletico-torreon-del-1": 65,
	"atletico-torreon-por-2": 60,
	"atletico-torreon-def-2": 77,
	"atletico-torreon-med-3": 88,
	"atletico-torreon-del-2": 70,
	"atletico-torreon-def-3": 68,
	"atletico-torreon-def-4": 75,
	"atletico-torreon-del-3": 74,
	# union-alfil
	"union-alfil-por-1": 73,
	"union-alfil-def-1": 76,
	"union-alfil-med-1": 78,
	"union-alfil-med-2": 75,
	"union-alfil-del-1": 79,
	"union-alfil-por-2": 74,
	"union-alfil-def-2": 72,
	"union-alfil-med-3": 77,
	"union-alfil-del-2": 62,
	"union-alfil-def-3": 65,
	"union-alfil-def-4": 87,
	"union-alfil-del-3": 69,
	# deportivo-gambito
	"deportivo-gambito-por-1": 57,
	"deportivo-gambito-def-1": 61,
	"deportivo-gambito-med-1": 49,
	"deportivo-gambito-med-2": 74,
	"deportivo-gambito-del-1": 58,
	"deportivo-gambito-por-2": 64,
	"deportivo-gambito-def-2": 52,
	"deportivo-gambito-med-3": 54,
	"deportivo-gambito-del-2": 77,
	"deportivo-gambito-def-3": 68,
	"deportivo-gambito-def-4": 47,
	"deportivo-gambito-del-3": 72,
	# peones-del-norte
	"peones-del-norte-por-1": 80,
	"peones-del-norte-def-1": 77,
	"peones-del-norte-med-1": 82,
	"peones-del-norte-med-2": 66,
	"peones-del-norte-del-1": 74,
	"peones-del-norte-por-2": 75,
	"peones-del-norte-def-2": 59,
	"peones-del-norte-med-3": 83,
	"peones-del-norte-del-2": 72,
	"peones-del-norte-def-3": 86,
	"peones-del-norte-def-4": 78,
	"peones-del-norte-del-3": 76,
}

static var _clubs: Dictionary = {}
static var _eleven: Dictionary = {}
static var _shirt_numbers: Dictionary = {}

static func _load_shirt_numbers() -> Dictionary:
	if not _shirt_numbers.is_empty():
		return _shirt_numbers
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(SHIRT_NUMBERS_PATH)
	)
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 1:
		push_error("Invalid Football identity shirt number catalog")
		return {}
	var numbers: Variant = parsed.get("numbersByPlayerId")
	if not (numbers is Dictionary) or numbers.size() != 72:
		push_error("Incomplete Football shirt number catalog")
		return {}
	_shirt_numbers = numbers
	return _shirt_numbers

static func _load_clubs() -> Dictionary:
	if not _clubs.is_empty():
		return _clubs
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if not (parsed is Dictionary) or int(parsed.get("version", 0)) != 1:
		push_error("Invalid Football match scouting snapshot")
		return {}
	var value: Variant = parsed.get("clubs")
	var full: Variant = parsed.get("eleven")
	if not (value is Dictionary) or value.size() != 6 or not (full is Dictionary) or full.size() != 6:
		push_error("Incomplete Football match scouting catalog")
		return {}
	_clubs = value
	_eleven = full
	return _clubs

static func starter(team_id: int, squad_index: int, team_size: int = 5) -> Dictionary:
	if team_id < 0 or team_id >= QUICK_MATCH_CLUBS.size():
		return {}
	if team_size != 5 and team_size != 11:
		return {}
	var expected_roles: Array = ELEVEN_ROLES if team_size == 11 else FIVE_ROLES
	if squad_index < 0 or squad_index >= expected_roles.size():
		return {}
	var club_data: Dictionary = _load_clubs()
	var club_id: String = QUICK_MATCH_CLUBS[team_id]
	var squad: Variant = club_data.get(club_id)
	if not (squad is Array) or squad.size() != 9:
		push_error("Missing Football match roster")
		return {}
	var player: Variant = {}
	if team_size == 5:
		player = squad[squad_index]
	else:
		var eleven_data: Variant = _eleven.get(club_id)
		if not (eleven_data is Dictionary):
			return {}
		var lineup_ids: Variant = eleven_data.get("lineupIds")
		var extra: Variant = eleven_data.get("extraPlayers")
		if not (lineup_ids is Array) or lineup_ids.size() != 11 or not (extra is Array) or extra.size() != 3:
			return {}
		var wanted_id: String = String(lineup_ids[squad_index])
		for candidate in squad:
			if candidate is Dictionary and String(candidate.get("id", "")) == wanted_id:
				player = candidate
				break
		if player.is_empty():
			for candidate in extra:
				if candidate is Dictionary and String(candidate.get("id", "")) == wanted_id:
					player = candidate
					break
	if not (player is Dictionary) or player.is_empty():
		return {}
	var stats: Variant = player.get("scouting")
	if not (stats is Dictionary):
		return {}
	if String(player.get("role", "")) != String(expected_roles[squad_index]) or String(player.get("id", "")).is_empty():
		return {}
	# A shirt belongs to a roster identity, NEVER to the active formation
	# slot. Future lineup reshuffles and transfers must carry/assign this
	# explicit profile property, not regenerate squad_index + 1.
	var number_lookup: Dictionary = _load_shirt_numbers()
	var shirt_number: Variant = number_lookup.get(String(player.get("id", "")))
	# JSON numeric scalars arrive as FLOAT in Godot even for integral
	# number literals. Reject fractions/nonfinite values, not valid 1..99.
	if typeof(shirt_number) not in [TYPE_INT, TYPE_FLOAT]:
		return {}
	var numbered: float = float(shirt_number)
	if is_nan(numbered) or is_inf(numbered) or numbered < 1.0 or numbered > 99.0 or floorf(numbered) != numbered:
		return {}
	for attribute in ATTRIBUTES:
		var value: Variant = stats.get(attribute)
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			return {}
		var rating := float(value)
		if is_nan(rating) or is_inf(rating) or rating < 1.0 or rating > 99.0 or floorf(rating) != rating:
			return {}
	# Caller gets a resolved match profile without mutating shared source
	# JSON, cached manager data or the snapshot's byte-integrity digest.
	var resolved: Dictionary = player.duplicate(true)
	resolved["scouting"]["vision"] = int(BASE_VISION_BY_PLAYER_ID.get(String(player["id"]), 75))
	resolved["shirtNumber"] = int(shirt_number)
	return resolved
