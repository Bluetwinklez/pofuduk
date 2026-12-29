extends RefCounted
## The colours, corner radii, thickness and text sizes of the menus. Two surfaces: paper (cream,
## soft shadow, no border) for information and token (a painted pill with a darker underside) for
## what can be pressed. Buttons are gold, ink blue or cream; coral only closes or destroys.

const INK := Color("142c49")
const PAPER := Color("fff3cf")
const GOLD := Color("ffc330")
const INK_BLUE := Color("2f5fa8")
const CREAM := Color("f4dfab")  ## the quiet button, one step darker than paper
const CORAL := Color("ef6851")
const DANGER := Color("bd3f2e")  ## coral deep enough for white words
const DISABLED := Color("d6ccb4")
const DISABLED_INK := Color("3f485e")
const SHADOW := Color(0.08, 0.13, 0.24, 0.085)  ## one of three layers of a soft shadow

const RADIUS_PAPER := 28.0
const RADIUS_TOKEN := 28.0
const THICKNESS := 6.0  ## height of the underside of a token
const HIGHLIGHT := 0.08  ## strength of the light on the upper half of a token

## The four text sizes, in units of the menus (25 is 13 pt on a 667 x 375 screen).
const TEXT_DISPLAY := 44
const TEXT_BUTTON := 32
const TEXT_LABEL := 28
const TEXT_CAPTION := 25
