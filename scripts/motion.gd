extends RefCounted
## "Reduce motion": every effect that shakes, freezes, flashes, blinks, tilts, zooms, bursts or
## bounces asks here. With the setting off each answer is the normal game. The older `shake`
## setting keeps working on its own.

const FLASH_GAP_MSEC := 340  ## at most three flashes a second
const TURN_SHARE := 0.45  ## of the speed of the automatic camera turning
const PARTICLE_SHARE := 0.3
const FEW_SHARE := 0.5  ## with the setting "particles" on less


static func reduced() -> bool:
	return bool(Game.setting("reduce_motion"))


## Camera shake and the dip of a hard landing.
static func shake() -> bool:
	return bool(Game.setting("shake")) and not reduced()


## Hit-stop: the world nearly stands still for a moment.
static func freeze() -> bool:
	return not reduced()


## Share of the airborne tilt, the pull-back and the intro's zoom: all or nothing.
static func camera_move() -> float:
	return 0.0 if reduced() else 1.0


static func turn() -> float:
	return TURN_SHARE if reduced() else 1.0


## Particles of one burst.
static func count(amount: int) -> int:
	return maxi(ceili(amount * particle_share()), 1)


static func particle_share() -> float:
	return PARTICLE_SHARE if reduced() else (FEW_SHARE if int(Game.setting("particles")) == 0 else 1.0)


## False when this node already flashed less than a third of a second ago.
static func may_flash(node: Object) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(node.get_meta(&"flashed", -FLASH_GAP_MSEC)) < FLASH_GAP_MSEC:
		return false
	node.set_meta(&"flashed", now)
	return true


## Instead of a pop: a short fade, not restarted more often than a flash may be.
static func fade(control: CanvasItem, from := 0.5, seconds := 0.2) -> Tween:
	if not may_flash(control):
		return null
	control.modulate.a = from
	var tween := control.create_tween()
	tween.tween_property(control, "modulate:a", 1.0, seconds)
	return tween


## Opacity of the tint that stands for the hurt blink: one slow fade over the whole time.
static func hurt_alpha(left: float, total: float) -> float:
	return 0.0 if left <= 0.0 else lerpf(0.15, 0.55, clampf(left / total, 0.0, 1.0))


## Strength of a warning colour: pulsing, or with reduced motion one soft fade in.
static func warn_amount(age: float, peak: float) -> float:
	return peak * (smoothstep(0.0, 0.3, age) if reduced() else absf(sin(age * 11.0)))
