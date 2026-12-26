extends RefCounted
## Size of the touch controls on the glass. The canvas grows with the screen, so a button that fits
## a phone would be a giant on a tablet. Works in points (about 1/160 inch on phones), as the
## systems do; where the density is unknown the layout is left alone.

## Diameter of the normal jump button in points.
const SMALLEST := 80.0
const LARGEST := 96.0
## No phone or tablet is higher than this in points. Above it the density is not to be trusted.
const HIGHEST_SCREEN := 1100.0

## Tests put the pixels per point here; 0 = ask the system.
static var density_override := 0.0


static func density() -> float:
	if density_override > 0.0:
		return density_override
	var scale := DisplayServer.screen_get_scale()
	if scale <= 1.0 and OS.has_feature("mobile"):
		scale = DisplayServer.screen_get_dpi() / 160.0
	return maxf(scale, 1.0)


## Canvas units in one point. A screen of unknown density counts as a phone 390 points high.
static func units_per_point(view: Viewport) -> float:
	var canvas := view.get_visible_rect().size
	var points := Vector2(view.get_window().size) / density()
	if canvas.x <= 0.0 or points.x <= 0.0 or minf(points.x, points.y) > HIGHEST_SCREEN:
		return 720.0 / 390.0
	return canvas.x / points.x


## Factor for controls laid out in canvas units, so that a button of `units` keeps its size limits.
static func correction(view: Viewport, units: float) -> float:
	var points := Vector2(view.get_window().size) / density()
	if points.x <= 0.0 or minf(points.x, points.y) > HIGHEST_SCREEN:
		return 1.0
	var natural := units / units_per_point(view)
	return clampf(clampf(natural, SMALLEST, LARGEST) / natural, 0.5, 1.6)
