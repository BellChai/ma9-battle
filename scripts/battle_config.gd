extends RefCounted
## Shared tuning values for the auto-battle demo.
## Positions use the 960 x 640 viewport coordinate space.

const ARENA := Rect2(205.0, 155.0, 700.0, 270.0)
const VIEWPORT_RECT := Rect2(0.0, 0.0, 960.0, 640.0)
const FIELD_RECT := Rect2(176.0, 56.0, 760.0, 389.0)
const DEPLOY_RECT := Rect2(230.0, 180.0, 300.0, 230.0)
const DEPLOY_MIN_DISTANCE := 44.0
const DRAG_RADIUS := 54.0

const KATHERINE_START := Vector2(415.0, 310.0)
const GRETA_START := Vector2(300.0, 360.0)
const JUDITH_START := Vector2(370.0, 240.0)
const SLIME_A_START := Vector2(700.0, 210.0)
const SLIME_B_START := Vector2(700.0, 370.0)
const SLIME_C_START := Vector2(820.0, 210.0)
const SLIME_D_START := Vector2(820.0, 370.0)

const AGILITY := {"katherine": 32.0, "judith": 26.0, "greta": 20.0, "slime_a": 18.0, "slime_b": 18.0, "slime_c": 18.0, "slime_d": 18.0}
## Base movement was increased by 50%: 150 -> 225. The buffed range
## (previously 160) scales by the same 1.5 factor: 225 -> 240.
const MOVE_BASE := 225.0
const MOVE_BUFFED := 240.0
const MOVE_ANGLE_DEG := 30.0
const MOVE_CHANCE_IN_RANGE := 0.80
const MOVE_SPEED := 340.0
const PATH_MAX_BOUNCES := 12

const KATHERINE_MAX_HP := 70.0
const KATHERINE_MAX_SHIELD := 35.0
const KATHERINE_BUFF_TURNS := 3
const KATHERINE_BUFF_DAMAGE := 1.5
const GRETA_MAX_HP := 170.0
const JUDITH_MAX_HP := 85.0
## Four slimes; each now has half of the previous 180 HP (90 each).
const SLIME_MAX_HP := 90.0

## Current skill roll: poke 20%, cat 50%, dragon 30%.
const GRETA_WEIGHTS := {"poke": 0.20, "cat": 0.50, "dragon": 0.30}
## Current extra-action roll: shield 40%, buff 40%, none 20%.
const KATHERINE_EXTRA_WEIGHTS := {"shield": 0.40, "buff": 0.40, "none": 0.20}

## Judith's roll: holy sword 30%, ranged light magic 40%, party heal 30%.
const JUDITH_WEIGHTS := {"holy_sword": 0.30, "light": 0.40, "heal": 0.30}

## Greta's and Judith's AoE aim search samples a 10 x 9 = 90 point grid over
## the movable arena, plus living enemies within that skill's range. Dragon's
## huge range includes the whole arena; light magic uses a 300px range.
const AOE_GRID_COLS := 10
const AOE_GRID_ROWS := 9

## Unit collision / push tuning.
## Only opposing teams collide. A heavier mover pushes a lighter opponent
## sideways by PUSH_DISTANCE (one 52px body width); others bounce off it.
const BODY_RADIUS := 26.0
const PUSH_DISTANCE := 52.0
const MAX_COLLISION_EVENTS := 64
const UNIT_MASS := {
	"katherine": 5.0,
	"judith": 4.0,
	"greta": 2.0,
	"slime_a": 3.0,
	"slime_b": 3.0,
	"slime_c": 3.0,
	"slime_d": 3.0,
}

## Initial command relationships for a fresh run.  Same-team pairs mean guard;
## opposing pairs mean attack (the CombatRelations registry decides the kind).
## These are editable before battle and while tactically paused.
const DEFAULT_RELATIONS := [
	{"source": "katherine", "target": "greta"},
	{"source": "judith", "target": "greta"},
]
## Guard ring settings applied to every guard group (one group per guard target).
const GUARD_RADIUS := 120.0
const GUARD_POINT_COUNT := 36
const GUARD_WEIGHT_SIGMA := 35.0
## Press to schedule a tactical pause at the end of the current turn.
const TACTICAL_PAUSE_KEY := KEY_SPACE
## Short fade/slide transition for the tactical-pause filter and tabletop props.
const PAUSE_FX_IN_TIME := 0.42
const PAUSE_FX_OUT_TIME := 0.28

## Every attack has a range. range is center-to-center, in viewport pixels.
## The dragon ray's 99999 range means "the whole field": it is always in range
## when aimed at a living target. Its visual beam is drawn to the viewport edge.
const SKILLS := {
	"stab": {"name": "剑刺", "range": 135.0, "damage": 10.0, "kind": "single"},
	"poke": {"name": "树枝戳戳", "range": 100.0, "damage": 5.0, "kind": "single"},
	# The cat AoE radius is now two thirds of the previous 110: 73.333... px.
	"cat": {"name": "黑猫投掷", "range": 330.0, "radius": 73.3333333333, "damage": 6.0, "kind": "cat"},
	"dragon": {"name": "龙射线", "range": 99999.0, "width": 120.0, "damage": 24.0, "kind": "dragon"},
	"bounce": {"name": "弹跳撞击", "range": 95.0, "damage": 4.0, "kind": "single"},
	"holy_sword": {"name": "圣剑", "range": 125.0, "damage": 12.0, "kind": "single"},
	"light": {"name": "光魔法", "range": 300.0, "radius": 80.0, "damage": 8.0, "kind": "light"},
	"heal": {"name": "圣光治疗", "range": 99999.0, "heal": 20.0, "kind": "heal"},
}

const CAT_AIR_TIME := 0.42
const CAT_LAND_TIME := 0.16
const CAT_SCRATCH_TIME := 0.16
const CAT_FLEE_TIME := 0.30
const CAT_RETURN_TIME := 0.38
const CAT_FRAME_PX := 96
const CAT_FRAME_COUNT := 4
const CAT_DRAW_SIZE := 96.0

const DRAGON_SUMMON_TIME := 0.45
const DRAGON_BEAM_TIME := 0.48
const DRAGON_FADE_TIME := 0.26
const DRAGON_FRAME_PX := 120
const DRAGON_DRAW_SIZE := 120.0

const RESULT_DELAY := 0.35
const SPEED_STEPS := [1.0, 2.0, 4.0]
const LOG_LIMIT := 5

## Single vertical sidebar on the left. 15 wide-but-short rows fit between
## the top banner and the bottom HUD (y=52..448 next to the 960x640 viewport).
const ORDER_PREVIEW := 15
const ORDER_ORIGIN := Vector2(16.0, 56.0)
const ORDER_CELL_SIZE := Vector2(148.0, 24.0)
const ORDER_GAP := Vector2(0.0, 2.0)
const ORDER_ANIM_TIME := 0.38

const COLOR_BG := Color("182333")
const COLOR_PANEL := Color("222b3a")
const COLOR_FIELD := Color("77876c")
const COLOR_CREAM := Color("eddbb7")
const COLOR_GOLD := Color("ebc976")
const COLOR_BLUE := Color("85c7e6")
const COLOR_RED := Color("ff997a")
const COLOR_MUTED := Color("98a3b4")
const COLOR_GREEN := Color("69bf84")

const KATHERINE_SHEET := "res://assets/characters/katherine.png"
const GRETA_SHEET := "res://assets/characters/greta.png"
const SLIME_SHEET := "res://Cute_Fantasy_Free/Enemies/Slime_Green.png"
const CAT_SHEET := "res://assets/effects/cat_sheet.png"
const DRAGON_SHEET := "res://assets/effects/dragon_sheet.png"