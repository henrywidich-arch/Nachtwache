extends RefCounted
## Full damage through x metres, floor z reached at y metres.
## w is the workbench gain per trigger, shared across shotgun pellets.
const PROFILE := {
	"rifle": Vector4(28, 60, 0.78, 9),
	"ak": Vector4(30, 65, 0.8, 10),
	"g36": Vector4(32, 68, 0.76, 10),
	"wirbel": Vector4(24, 56, 0.7, 9),
	"falke": Vector4(38, 74, 0.85, 13),
	"kobalt": Vector4(30, 62, 0.76, 12),
	"p90": Vector4(10, 30, 0.4, 5),
	"ump": Vector4(15, 36, 0.52, 8),
	"mp7": Vector4(12, 32, 0.44, 7),
	"badger": Vector4(19, 46, 0.61, 8),
	"shotgun": Vector4(8, 20, 0.33, 36),
	"pistol": Vector4(14, 38, 0.5, 7),
	"usp": Vector4(20, 46, 0.65, 11),
	"g18": Vector4(8, 24, 0.34, 4),
	"deagle": Vector4(24, 52, 0.7, 21),
	"hornet": Vector4(9, 26, 0.36, 4),
	"revolver": Vector4(26, 58, 0.74, 20),
	"autoshotgun": Vector4(6, 17, 0.24, 20),
	"sniper": Vector4(90, 90, 1, 44),
	"mg": Vector4(26, 58, 0.69, 8),
	"adler": Vector4(34, 72, 0.77, 9),
	"mg2": Vector4(32, 65, 0.76, 10),
	"minigun": Vector4(19, 46, 0.54, 4),
	"m14": Vector4(43, 76, 0.85, 17),
	"svd": Vector4(65, 90, 0.93, 32),
	"nitro": Vector4(24, 55, 0.7, 52),
	"fifty": Vector4(90, 90, 1, 80),
}

## Extra cone beyond the close-range segment. Optics still steady the first segment.
const SCATTER := {"p90": 0.036, "ump": 0.026, "mp7": 0.032, "hornet": 0.042, "g18": 0.046}

static func scatter(extra: float, aiming: bool) -> Vector2:
	return Vector2.from_angle(randf() * TAU) * sqrt(randf()) * extra * (1.0 if aiming else 1.35)

static func force(id: String, metres: float) -> float:
	var curve: Vector4 = PROFILE[id]
	if metres <= curve.x or curve.z == 1.0:
		return 1.0
	if id == "shotgun":
		# Preserve the pump's familiar 50% at 17 metres.
		return maxf(curve.z, 1.0 - (metres - curve.x) / 18.0)
	return lerpf(1.0, curve.z, smoothstep(curve.x, curve.y, metres))

static func per_round(id: String, data: Dictionary, level: int) -> float:
	return float(data.damage) + (PROFILE[id] as Vector4).w * level / int(data.get("pellets", 1))

static func at_distance(id: String, data: Dictionary, level: int, metres: float) -> float:
	return per_round(id, data, level) * force(id, metres)
