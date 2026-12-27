extends RefCounted
## Each channel has three keys: anticipation, contact, follow-through.
## Angles are radians (pitch, yaw, bank). Foot offsets are in metres.
## Unlisted parts keep their ordinary pose. Authored channels ease back to rest.
const KEYS := [Vector3(0.16, 0.32, 0.58), Vector3(0.19, 0.49, 0.72), Vector3(0.17, 0.72, 0.88)]
## The whole body from the feet, the same for every animal, so the three hits differ even from
## behind: 1 stretches along the lunge, 2 spreads out in the spin, 3 grows tall and lands flat.
const SIZES := [
	[Vector3(1.12, 0.84, 1.0), Vector3(0.88, 0.94, 1.28), Vector3(0.94, 0.98, 1.12)],
	[Vector3(0.88, 1.12, 0.88), Vector3(1.22, 0.86, 1.22), Vector3(1.10, 0.94, 1.10)],
	[Vector3(0.80, 1.30, 0.80), Vector3(1.42, 0.62, 1.42), Vector3(1.24, 0.76, 1.24)],
]
## A striking limb, ear or tail grows this much at the contact, so it shows on a phone.
const LIMB_GROWTH := 0.5
const POSES := {
	"chick": [
		{ # Peck: wings back, then a low jab with one wing out as a counterweight.
			"Body": [Vector3(0.30, 0, 0.12), Vector3(-0.66, -0.55, -0.20), Vector3(-0.46, -0.35, 0.08)],
			"Head": [Vector3(0.38, 0, 0), Vector3(-0.58, 0, 0), Vector3(0.20, 0, 0)],
			"ArmL": [Vector3(0.9, 0, 0.45), Vector3(-0.3, 0, -1.9), Vector3(0.15, 0, -1.2)],
			"Tail": [Vector3(0.35, 0, 0), Vector3(-0.66, -0.45, 0), Vector3(-0.25, 0.4, 0)],
		},
		{ # Wing slap.
			"Body": [Vector3(0.05, 0, -0.26), Vector3(-0.12, 0, 0.36), Vector3(0.10, 0, 0.24)],
			"ArmL": [Vector3(0.55, -0.8, -1.05), Vector3(-0.55, 0.38, -1.72), Vector3(-0.95, 0.8, -0.85)],
			"ArmR": [Vector3(-0.45, 0, 0.4), Vector3(0.45, 0, 0.72), Vector3(0.52, 0, 0.38)],
		},
		{ # Flap slam: wings overhead, then down and out.
			"Body": [Vector3(0.32, 0, 0), Vector3(-0.53, 0, 0), Vector3(-0.38, 0, 0)],
			"ArmL": [Vector3(-0.25, 0, -2.5), Vector3(-1.4, 0, -0.65), Vector3(0.45, 0, -1.05)],
			"ArmR": [Vector3(-0.25, 0, 2.5), Vector3(-1.4, 0, 0.65), Vector3(0.45, 0, 1.05)],
			"FootLAt": [Vector3(-0.02, 0.19, 0.14), Vector3(-0.07, 0.05, -0.18), Vector3(-0.04, 0.06, -0.08)],
			"FootRAt": [Vector3(0.02, 0.19, 0.14), Vector3(0.07, 0.05, -0.18), Vector3(0.04, 0.06, -0.08)],
		},
	],
	"cat": [
		{ # Left paw.
			"Body": [Vector3(0.16, 0.20, 0.18), Vector3(-0.23, -0.72, -0.30), Vector3(-0.12, -0.55, -0.19)],
			"ArmL": [Vector3(1.10, -0.42, -0.76), Vector3(-0.85, 0.3, -2.1), Vector3(-1.0, 0.8, -1.1)],
			"Tail": [Vector3(-0.22, -0.72, 0), Vector3(-0.2, 0.91, 0), Vector3(-0.2, 0.50, 0)],
		},
		{ # Right paw, sweeping out through the turn.
			"Body": [Vector3(0, 0, -0.20), Vector3(-0.15, 0, 0.29), Vector3(0.05, 0, 0.22)],
			"ArmR": [Vector3(0.9, 0.42, 0.58), Vector3(-0.7, -0.5, 2.15), Vector3(-0.92, -0.85, 1.1)],
			"Tail": [Vector3(-0.22, 0.75, 0), Vector3(-0.18, -0.91, 0), Vector3(-0.22, -0.65, 0)],
		},
		{ # Pounce, both paws and tucked hind feet.
			"Body": [Vector3(0.36, 0, 0), Vector3(-0.88, 0, 0), Vector3(-0.65, 0, 0)],
			"ArmL": [Vector3(0.68, 0, -0.86), Vector3(-1.28, 0, -0.85), Vector3(-0.71, 0, -0.52)],
			"ArmR": [Vector3(0.68, 0, 0.86), Vector3(-1.28, 0, 0.85), Vector3(-0.71, 0, 0.52)],
			"FootLAt": [Vector3(-0.06, 0.19, -0.12), Vector3(-0.05, 0.29, 0.25), Vector3(-0.03, 0.22, 0.18)],
			"FootRAt": [Vector3(0.06, 0.19, -0.12), Vector3(0.05, 0.29, 0.25), Vector3(0.03, 0.22, 0.18)],
		},
	],
	"rabbit": [
		{ # Ear whip, visible well above the head.
			"Body": [Vector3(0.25, 0.14, 0.20), Vector3(-0.35, -0.55, -0.32), Vector3(-0.18, -0.35, -0.23)],
			"Head": [Vector3(0.2, 0.34, 0), Vector3(-0.3, -0.4, 0), Vector3(-0.12, -0.3, 0)],
			"EarL": [Vector3(0.75, 0, 0.41), Vector3(-0.85, 0, 1.02), Vector3(-0.55, 0, 0.92)],
			"EarR": [Vector3(0.83, 0, -0.52), Vector3(-1.05, 0, 0.52), Vector3(-0.45, 0, 0.62)],
		},
		{ # High kick with one foot shooting sideways and forward.
			"Body": [Vector3(-0.18, 0, 0.19), Vector3(0.42, 0, 0.38), Vector3(0.24, 0, 0.2)],
			"FootR": [Vector3(-0.9, 0, 0), Vector3(1.14, 0.75, 0.36), Vector3(0.52, 0.5, 0.25)],
			"FootRAt": [Vector3(0.04, 0.28, 0.18), Vector3(0.28, 0.43, -0.38), Vector3(0.21, 0.24, -0.21)],
			"ArmL": [Vector3(-0.38, 0, -0.4), Vector3(0.1, 0, -1.4), Vector3(0.2, 0, -0.8)],
		},
		{ # Upright stomp, ears out and both feet forward.
			"Body": [Vector3(0.27, 0, 0), Vector3(0.39, 0, 0), Vector3(0.14, 0, 0)],
			"EarL": [Vector3(0.64, 0, 0.24), Vector3(-0.28, 0, 0.84), Vector3(0.67, 0, 0.5)],
			"EarR": [Vector3(0.64, 0, -0.24), Vector3(-0.28, 0, -0.84), Vector3(0.67, 0, -0.5)],
			"FootLAt": [Vector3(-0.04, 0.22, 0.01), Vector3(-0.10, 0.12, -0.35), Vector3(-0.08, 0.08, -0.2)],
			"FootRAt": [Vector3(0.04, 0.22, 0.01), Vector3(0.10, 0.12, -0.35), Vector3(0.08, 0.08, -0.2)],
			"ArmL": [Vector3(-0.6, 0, -1.8), Vector3(0.45, 0, -1.4), Vector3(0.18, 0, -0.8)],
			"ArmR": [Vector3(-0.6, 0, 1.8), Vector3(0.45, 0, 1.4), Vector3(0.18, 0, 0.8)],
		},
	],
	"frog": [
		{ # Belly bump: lean back, open both arms.
			"Body": [Vector3(-0.22, 0, 0), Vector3(0.65, 0, 0), Vector3(0.42, 0, 0)],
			"ArmL": [Vector3(-0.95, 0, -0.32), Vector3(0.54, 0, -1.66), Vector3(0.37, 0, -1.1)],
			"ArmR": [Vector3(-0.95, 0, 0.32), Vector3(0.54, 0, 1.66), Vector3(0.37, 0, 1.1)],
		},
		{ # Low leg sweep, against a long opposite arm.
			"Body": [Vector3(0.1, 0, -0.12), Vector3(-0.42, 0, -0.34), Vector3(-0.22, 0, -0.24)],
			"FootRAt": [Vector3(0, 0.02, 0), Vector3(0, 0.09, 0), Vector3(0, 0.06, 0)],
			"FootL": [Vector3(0.1, 0.2, 0), Vector3(-0.3, 1.24, 0.2), Vector3(-0.14, 0.8, 0.12)],
			"FootLAt": [Vector3(0.02, 0.12, 0.13), Vector3(-0.35, 0.18, -0.24), Vector3(-0.26, 0.14, -0.18)],
			"ArmR": [Vector3(0.12, 0, 0.68), Vector3(0.2, 0, 1.37), Vector3(0.24, 0, 0.82)],
		},
		{ # Spread-eagle belly flop.
			"Body": [Vector3(0.15, 0, 0), Vector3(-1.35, 0, 0), Vector3(-1.12, 0, 0)],
			"ArmL": [Vector3(-0.3, 0, -1.35), Vector3(-0.3, 0, -1.75), Vector3(0.0, 0, -1.30)],
			"ArmR": [Vector3(-0.3, 0, 1.35), Vector3(-0.3, 0, 1.75), Vector3(0.0, 0, 1.30)],
			"FootLAt": [Vector3(-0.13, 0.16, -0.08), Vector3(-0.27, 0.29, 0.18), Vector3(-0.20, 0.24, 0.12)],
			"FootRAt": [Vector3(0.13, 0.16, -0.08), Vector3(0.27, 0.29, 0.18), Vector3(0.20, 0.24, 0.12)],
		},
	],
	"fox": [
		{ # Snap and pull: muzzle jabs across the line of the rearward tail.
			"Body": [Vector3(0.25, 0.22, -0.20), Vector3(-0.56, -0.62, 0.24), Vector3(-0.34, -0.40, 0.14)],
			"Head": [Vector3(0.38, -0.18, 0), Vector3(-0.52, 0.45, 0.1), Vector3(-0.16, 0.32, 0)],
			"Tail": [Vector3(-0.24, -0.80, 0), Vector3(-0.2, 0.80, 0), Vector3(-0.2, 0.63, 0)],
			"ArmR": [Vector3(0.58, 0, 0.39), Vector3(-0.55, 0, 1.10), Vector3(-0.40, 0, 0.78)],
		},
		{ # Tail spin, with the opposite paw thrown out.
			"Body": [Vector3(0.12, 0, 0.20), Vector3(-0.26, 0, -0.30), Vector3(-0.08, 0, -0.24)],
			"Tail": [Vector3(-0.2, 0.70, 0), Vector3(-0.3, -1.38, 0), Vector3(-0.22, -1.10, 0)],
			"ArmR": [Vector3(-0.4, 0, 0.56), Vector3(0.25, 0, 1.46), Vector3(0.28, 0, 1.0)],
		},
		{ # Long pounce, front paws forward and tail trailing high.
			"Body": [Vector3(0.38, 0, 0), Vector3(-1.0, 0, 0), Vector3(-0.72, 0, 0)],
			"Tail": [Vector3(0.32, 0.46, 0), Vector3(-0.64, 0.15, 0), Vector3(-0.48, -0.40, 0)],
			"ArmL": [Vector3(-0.5, 0, -0.52), Vector3(-1.48, 0, -0.58), Vector3(-0.90, 0, -0.41)],
			"ArmR": [Vector3(-0.5, 0, 0.52), Vector3(-1.48, 0, 0.58), Vector3(-0.90, 0, 0.41)],
			"FootLAt": [Vector3(0, 0.18, -0.11), Vector3(-0.05, 0.29, 0.22), Vector3(-0.02, 0.22, 0.14)],
			"FootRAt": [Vector3(0, 0.18, -0.11), Vector3(0.05, 0.29, 0.22), Vector3(0.02, 0.22, 0.14)],
		},
	],
	"penguin": [
		{ # Flipper slap, one high, one back.
			"Body": [Vector3(0.08, -0.23, -0.21), Vector3(-0.15, 0.68, 0.38), Vector3(-0.11, 0.45, 0.25)],
			"ArmR": [Vector3(0.8, 0, 0.96), Vector3(-1.40, -0.47, 1.55), Vector3(-0.82, -0.86, 0.93)],
			"FootLAt": [Vector3(0, 0.02, 0), Vector3(0, 0.08, 0), Vector3(0, 0.05, 0)],
			"ArmL": [Vector3(-0.55, 0, -0.26), Vector3(0.85, 0, -0.60), Vector3(0.50, 0, -0.46)],
		},
		{ # Upright spin, two flippers spread.
			"Body": [Vector3(0.17, 0, 0.08), Vector3(0.10, 0, -0.24), Vector3(0.12, 0, -0.16)],
			"ArmL": [Vector3(-0.55, 0, -0.48), Vector3(0.1, 0, -1.62), Vector3(0.2, 0, -1.15)],
			"ArmR": [Vector3(-0.55, 0, 0.48), Vector3(0.1, 0, 1.62), Vector3(0.2, 0, 1.15)],
			"FootLAt": [Vector3(-0.02, 0.04, 0.04), Vector3(-0.03, 0.19, -0.06), Vector3(0, 0.12, -0.04)],
		},
		{ # Belly slide, flippers swept behind like skids.
			"Body": [Vector3(0.16, 0, 0), Vector3(-1.33, 0, 0), Vector3(-1.22, 0, 0)],
			"Head": [Vector3(-0.25, 0, 0), Vector3(0.7, 0, 0), Vector3(0.57, 0, 0)],
			"ArmL": [Vector3(-0.52, 0, -1.3), Vector3(1.05, 0, -0.52), Vector3(1.15, 0, -0.31)],
			"ArmR": [Vector3(-0.52, 0, 1.3), Vector3(1.05, 0, 0.52), Vector3(1.15, 0, 0.31)],
			"FootLAt": [Vector3(0, 0.21, 0.09), Vector3(-0.07, 0.36, 0.12), Vector3(-0.05, 0.29, 0.11)],
			"FootRAt": [Vector3(0, 0.21, 0.09), Vector3(0.07, 0.36, 0.12), Vector3(0.05, 0.29, 0.11)],
		},
	],
	"raccoon": [
		{
			"Body": [Vector3(0.13, 0.35, 0.16), Vector3(-0.43, -0.82, -0.21), Vector3(-0.2, -0.45, -0.15)],
			"ArmL": [Vector3(0.88, -0.52, -0.78), Vector3(-1.12, 0.38, -1.63), Vector3(-0.69, 0.64, -0.94)],
			"Tail": [Vector3(0.18, -0.65, 0), Vector3(-0.23, 0.61, 0), Vector3(-0.12, 0.31, 0)],
		},
		{
			"Body": [Vector3(0.06, 0, 0.22), Vector3(-0.18, 0, -0.32), Vector3(0.11, 0, -0.18)],
			"Tail": [Vector3(0.18, 0.86, 0), Vector3(0.29, -1.29, 0), Vector3(0.22, -0.75, 0)],
			"ArmR": [Vector3(-0.69, 0, 0.68), Vector3(0.34, 0, 1.51), Vector3(0.12, 0, 0.93)],
		},
		{
			"Body": [Vector3(0.21, 0, 0), Vector3(-0.62, 0, 0), Vector3(-0.31, 0, 0)],
			"ArmL": [Vector3(-1.58, 0, -1.25), Vector3(-0.39, 0, -1.79), Vector3(0.20, 0, -0.84)],
			"ArmR": [Vector3(-1.58, 0, 1.25), Vector3(-0.39, 0, 1.79), Vector3(0.20, 0, 0.84)],
			"Tail": [Vector3(0.56, 0, 0), Vector3(-0.49, 0, 0), Vector3(-0.24, 0, 0)],
		},
	],
	"crocodile": [
		{
			"Body": [Vector3(0.39, 0.15, 0.10), Vector3(-0.75, -0.45, -0.13), Vector3(-0.42, -0.27, 0.03)],
			"Head": [Vector3(0.63, 0.16, 0), Vector3(-0.66, -0.14, 0), Vector3(-0.24, 0, 0)],
			"ArmR": [Vector3(0.76, 0, 0.60), Vector3(-0.29, 0, 1.04), Vector3(0.21, 0, 0.78)],
		},
		{
			"Body": [Vector3(0.07, 0, -0.17), Vector3(-0.29, 0, 0.32), Vector3(-0.15, 0, 0.18)],
			"Tail": [Vector3(0.42, -0.76, 0), Vector3(0.31, 1.43, 0), Vector3(0.26, 0.85, 0)],
			"ArmL": [Vector3(-0.64, 0, -0.32), Vector3(0.25, 0, -1.53), Vector3(0.09, 0, -0.98)],
		},
		{
			"Body": [Vector3(0.27, 0, 0), Vector3(-0.90, 0, 0), Vector3(-0.65, 0, 0)],
			"Head": [Vector3(-0.32, 0, 0), Vector3(0.48, 0, 0), Vector3(0.32, 0, 0)],
			"ArmL": [Vector3(-0.71, 0, -1.41), Vector3(0.48, 0, -1.81), Vector3(0.28, 0, -1.14)],
			"ArmR": [Vector3(-0.71, 0, 1.41), Vector3(0.48, 0, 1.81), Vector3(0.28, 0, 1.14)],
			"Tail": [Vector3(-0.39, 0, 0), Vector3(0.67, 0, 0), Vector3(0.36, 0, 0)],
		},
	],
}


static func sample(channels: Dictionary, part: String, hit: int, u: float) -> Vector3:
	if not channels.has(part):
		return Vector3.ZERO
	var values: Array = channels[part]
	var time: Vector3 = KEYS[hit - 1]
	var a: Vector3 = values[0]
	var b: Vector3 = values[1]
	var c: Vector3 = values[2]
	if u < time.x:
		return a * smoothstep(0.0, time.x, u)
	if u < time.y:
		return a.lerp(b, smoothstep(time.x, time.y, u))
	if u < time.z:
		return b.lerp(c, smoothstep(time.y, time.z, u))
	return c * (1.0 - smoothstep(time.z, 1.0, u))


## Scale of the whole body; `calm` keeps less than half of it.
static func size(hit: int, u: float, calm: bool) -> Vector3:
	var offsets := {"Size": [SIZES[hit - 1][0] - Vector3.ONE, SIZES[hit - 1][1] - Vector3.ONE,
			SIZES[hit - 1][2] - Vector3.ONE]}
	return Vector3.ONE + sample(offsets, "Size", hit, u) * (0.4 if calm else 1.0)


## Scale of a striking part.
static func growth(hit: int, u: float) -> float:
	var keys: Vector3 = KEYS[hit - 1]
	return 1.0 + LIMB_GROWTH * smoothstep(0.0, keys.y, u) * (1.0 - smoothstep(keys.z, 1.0, u))


static func spin(u: float, calm: bool) -> float:
	var wind := -0.38 * smoothstep(0.0, 0.19, u)
	var sweep := smoothstep(0.19, 0.88, u)
	if calm:
		return (wind + 1.30 * sweep) * (1.0 - smoothstep(0.68, 1.0, u))
	return lerpf(wind, TAU, sweep)


## Same parabola as the physical hop, for deterministic pose pictures.
static func hop_height(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return 2.4 * u * (1.0 - u)
