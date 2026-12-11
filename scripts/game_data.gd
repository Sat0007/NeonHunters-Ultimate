extends RefCounted

const CAMPAIGN_MISSIONS := 24

const CHARACTERS := [
	{"id":"shadow", "name":"SHADOW", "role":"AGILE COMBAT SPECIALIST", "ability":"PHASE DASH", "ability_kind":"dash", "hp":100, "speed":312.0, "jump":-620.0, "color":"#35e8ff", "accent":"#e8fbff"},
	{"id":"titan", "name":"TITAN", "role":"HEAVY WEAPONS SPECIALIST", "ability":"AEGIS SHIELD", "ability_kind":"shield", "hp":150, "speed":238.0, "jump":-560.0, "color":"#ff9b38", "accent":"#ffe0a2"},
	{"id":"rex9", "name":"REX-9", "role":"ADVANCED ROBOTIC FIGHTER", "ability":"OVERDRIVE", "ability_kind":"overdrive", "hp":115, "speed":274.0, "jump":-585.0, "color":"#9d7bff", "accent":"#e9ddff"}
]

const ENVIRONMENTS := [
	{"name":"NEON DISTRICT", "sky":"#080b20", "far":"#111a38", "near":"#1d2850", "ground":"#111322", "neon":"#31efff", "accent":"#ff477e", "hazard":"acid"},
	{"name":"SUNKEN HARBOR", "sky":"#071827", "far":"#0b3040", "near":"#17505a", "ground":"#10232b", "neon":"#40e7d2", "accent":"#ff9e57", "hazard":"water"},
	{"name":"DUSTFALL BADLANDS", "sky":"#24152c", "far":"#542b43", "near":"#85434a", "ground":"#321e32", "neon":"#ffbd5e", "accent":"#ff5c62", "hazard":"fire"},
	{"name":"FROSTLINE LABS", "sky":"#09192a", "far":"#173b58", "near":"#28647c", "ground":"#132332", "neon":"#7beaff", "accent":"#d377ff", "hazard":"ice"},
	{"name":"VERDANT RUINS", "sky":"#091b22", "far":"#174135", "near":"#26714e", "ground":"#13261e", "neon":"#8bff8d", "accent":"#ffd95b", "hazard":"toxin"},
	{"name":"SKYRAIL HEIGHTS", "sky":"#10112b", "far":"#29255b", "near":"#4c3781", "ground":"#17152f", "neon":"#a27dff", "accent":"#5ce7ff", "hazard":"electric"},
	{"name":"BLACKSITE ZERO", "sky":"#101018", "far":"#242a36", "near":"#414b59", "ground":"#171a22", "neon":"#e5f0ff", "accent":"#ff4b61", "hazard":"laser"},
	{"name":"ORBITAL CORE", "sky":"#080b23", "far":"#1c2452", "near":"#343e78", "ground":"#11162b", "neon":"#59f2ff", "accent":"#ff5bcc", "hazard":"plasma"}
]

const WEAPON_NAMES := [
	"VOLT PISTOL", "PULSE SMG", "ARC SHOTGUN", "RAIL LANCE", "PLASMA CARBINE",
	"TWIN FANG", "NOVA BURST", "PHASE BEAM", "ION REPEATER", "CRYO SPIKER",
	"INFERNO SPRAYER", "STORM DISC", "TESLA FORK", "GRAVITY WELL", "RICOCHET BLADE",
	"ECHO CANNON", "COMET LAUNCHER", "SINGULARITY RIFLE", "VORTEX MAW", "SUNBURST",
	"HEX DRIVER", "BLACKSTAR", "HYPERION", "REAPER ARRAY", "OMEGA PRISM"
]

const ENEMY_NAMES := [
	"STREET RUNNER", "NEON GUNNER", "SKY SKIMMER", "IRON BRUTE", "LONGSIGHT", "RIOT WARDEN",
	"ALLEY STALKER", "PULSE TROOPER", "WASP DRONE", "BREACHER", "REDLINE SNIPER", "AEGIS GUARD",
	"RAIL JACKAL", "VOLT CULTIST", "SCOUT ORB", "PILEDRIVER", "GLASS EYE", "BULWARK",
	"PHASE HOUND", "BURNER", "MINE WISP", "TUNNELER", "SPECTER", "RIOT ENGINEER",
	"VOID MITE", "SKY PIRATE", "CRYO HUNTER", "SIEGE FRAME", "NULL CASTER", "DREAD MARSHAL"
]

const BOSS_NAMES := [
	"THE IRON WARDEN", "MOTHER OF WIRES", "DUSTFALL COLOSSUS", "FROSTBITE PRIME",
	"VERDANT TYRANT", "SKYRAIL EXECUTOR", "BLACKSITE OVERSEER", "ORBITAL DREADNOUGHT",
	"THE HOLLOW KING", "REDSHIFT BEHEMOTH", "NEON SOVEREIGN", "OMEGA // FINAL FORM"
]

static func character(index: int) -> Dictionary:
	return CHARACTERS[posmod(index, CHARACTERS.size())].duplicate(true)

static func environment(index: int) -> Dictionary:
	return ENVIRONMENTS[posmod(index, ENVIRONMENTS.size())].duplicate(true)

static func mission(number: int) -> Dictionary:
	var mission_number: int = clampi(number, 1, CAMPAIGN_MISSIONS)
	var boss_index: int = int(mission_number / 2) - 1 if mission_number % 2 == 0 else -1
	var env_index: int = int((mission_number - 1) / 3) % ENVIRONMENTS.size()
	var env: Dictionary = ENVIRONMENTS[env_index]
	return {
		"number": mission_number,
		"environment": env_index,
		"title": str(env.name) + " // OPERATION %02d" % mission_number,
		"briefing": "Recover the signal core. Leave no hunter behind.",
		"boss_index": boss_index,
		"enemy_count": 5 + int(mission_number / 2),
		"world_width": 3600.0 + float(mission_number % 4) * 260.0,
		"reward": 100 + mission_number * 25
	}

static func weapon(index: int, overclock_level: int = 0) -> Dictionary:
	var i: int = posmod(index, WEAPON_NAMES.size())
	var tier: int = int(i / 5)
	var profile: Dictionary = [
		{"damage":18.0, "rate":0.25, "speed":820.0, "spread":0.0, "pellets":1, "pierce":0, "splash":0.0},
		{"damage":11.0, "rate":0.11, "speed":780.0, "spread":0.025, "pellets":1, "pierce":0, "splash":0.0},
		{"damage":9.0, "rate":0.48, "speed":680.0, "spread":0.24, "pellets":5, "pierce":0, "splash":0.0},
		{"damage":42.0, "rate":0.72, "speed":1180.0, "spread":0.0, "pellets":1, "pierce":2, "splash":0.0},
		{"damage":26.0, "rate":0.36, "speed":900.0, "spread":0.06, "pellets":2, "pierce":1, "splash":18.0}
	][i % 5].duplicate(true)
	var scale: float = 1.0 + float(tier) * 0.19
	profile["damage"] = float(profile["damage"]) * scale
	profile["rate"] = maxf(0.075, float(profile["rate"]) * (1.0 - float(tier) * 0.035))
	profile["speed"] = float(profile["speed"]) * (1.0 + float(tier) * 0.045)
	profile["pierce"] = int(profile["pierce"]) + int(tier / 2)
	if tier >= 3 and float(profile["spread"]) > 0.0:
		profile["pellets"] = int(profile["pellets"]) + 1
	profile["name"] = WEAPON_NAMES[i]
	profile["index"] = i
	profile["color"] = ["#67f7ff", "#ff66bf", "#ffc05e", "#e9f4ff", "#9b73ff"][i % 5]
	profile["splash"] = float(profile["splash"]) * scale + (12.0 * float(tier) if tier >= 4 else 0.0)
	var mk_level := clampi(overclock_level, 0, 3)
	profile["damage"] = float(profile["damage"]) * (1.0 + 0.28 * float(mk_level))
	profile["rate"] = maxf(0.055, float(profile["rate"]) * pow(0.91, float(mk_level)))
	profile["speed"] = float(profile["speed"]) * (1.0 + 0.06 * float(mk_level))
	if mk_level >= 2:
		profile["pierce"] = int(profile["pierce"]) + 1
	if mk_level >= 3 and float(profile["spread"]) > 0.0:
		profile["pellets"] = int(profile["pellets"]) + 1
	profile["overclock"] = mk_level
	profile["tier"] = tier + 1
	return profile

static func enemy(index: int, mission_number: int) -> Dictionary:
	var i: int = posmod(index, ENEMY_NAMES.size())
	var archetype: String = ["runner", "gunner", "flyer", "brute", "sniper", "shield"][i % 6]
	var colors: Array[String] = ["#ed4d78", "#de527b", "#6bd9ff", "#bd4d61", "#c78bff", "#f29d45"]
	return {
		"name": ENEMY_NAMES[i],
		"archetype": archetype,
		"hp": 36 + i * 2 + mission_number * 3,
		"speed": 58.0 + float(i % 5) * 13.0,
		"damage": 8 + int(i / 6),
		"color": colors[i % colors.size()],
		"score": 80 + i * 7,
		"fire_rate": 1.25 - float(i % 4) * 0.12
	}

static func boss(index: int, mission_number: int) -> Dictionary:
	var i: int = posmod(index, BOSS_NAMES.size())
	return {
		"name": BOSS_NAMES[i],
		"hp": 720 + i * 85 + mission_number * 45,
		"speed": 28.0 + float(i % 4) * 5.0,
		"damage": 16 + i % 5,
		"fire_rate": 0.78 - float(i % 4) * 0.08,
		"color": ["#a23d77", "#7d5cff", "#ba542f", "#3a93bc", "#4e995c", "#8154c0"][i % 6],
		"attack": ["crossfire", "fan", "burst", "charge"][i % 4]
	}
