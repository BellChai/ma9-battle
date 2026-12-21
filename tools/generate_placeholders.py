"""Generate the simple placeholder cat and dragon sheets used by the demo."""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "assets" / "effects"
SS = 4

CAT_FRAME = 96
DRAGON_FRAME = 120

CAT_BLACK = (25, 27, 36, 255)
CAT_DARK = (15, 17, 24, 255)
CAT_FUR = (47, 52, 69, 255)
CAT_LIGHT = (68, 75, 97, 255)
CAT_EYE = (255, 222, 91, 255)
CAT_PINK = (240, 143, 168, 255)
CAT_INNER = (145, 68, 95, 255)
CAT_CLAW = (255, 218, 128, 255)
CAT_WHISKER = (229, 224, 210, 220)
CAT_WHITE = (255, 250, 231, 255)
DRAGON_BODY = (111, 75, 184, 255)
DRAGON_LIGHT = (146, 106, 219, 255)
DRAGON_DARK = (65, 42, 114, 255)
DRAGON_BELLY = (238, 183, 104, 255)
DRAGON_HORN = (255, 229, 164, 255)
DRAGON_GOLD = (255, 201, 86, 255)
DRAGON_MOUTH = (70, 22, 50, 255)
DRAGON_GLOW = (255, 146, 63, 255)
DRAGON_FLAME = (255, 238, 163, 255)
DRAGON_WHITE = (255, 250, 231, 255)


def new_canvas(w: int, h: int) -> Image.Image:
    return Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))


def sc(box):
    return tuple(int(v * SS) for v in box)


def pts(points):
    return [(int(x * SS), int(y * SS)) for x, y in points]


def ell(draw, box, fill, outline=None, width=1):
    draw.ellipse(sc(box), fill=fill, outline=outline, width=max(1, int(width * SS)))


def poly(draw, points, fill, outline=None, width=1):
    p = pts(points)
    draw.polygon(p, fill=fill)
    if outline is not None:
        draw.line(p + [p[0]], fill=outline, width=max(1, int(width * SS)), joint="curve")


def ln(draw, points, fill, width, joint="curve"):
    draw.line(pts(points), fill=fill, width=max(1, int(width * SS)), joint=joint)


def save_frames(name: str, frames, w: int, h: int) -> None:
    sheet = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        down = frame.resize((w, h), Image.Resampling.LANCZOS)
        sheet.alpha_composite(down, (i * w, 0))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT_DIR / name)
    print("wrote", OUT_DIR / name, sheet.size)


def cat_face(draw, x, y, size=1.0, open_mouth=False, squint=False):
    """Small helper for a right-facing cat head (the caller draws ears/outline)."""
    # eye
    if squint:
        ln(draw, [(x + 17 * size, y + 9 * size), (x + 25 * size, y + 11 * size)], CAT_EYE, 3.2 * size)
    else:
        ell(draw, (x + 17 * size, y + 5 * size, x + 25 * size, y + 15 * size), CAT_EYE)
        ell(draw, (x + 20 * size, y + 6 * size, x + 23 * size, y + 14 * size), CAT_BLACK)
        ell(draw, (x + 21 * size, y + 7 * size, x + 23 * size, y + 9 * size), CAT_WHITE)
    # nose and mouth
    poly(draw, [(x + 30 * size, y + 15 * size), (x + 34 * size, y + 15 * size), (x + 32 * size, y + 19 * size)], CAT_PINK)
    if open_mouth:
        ell(draw, (x + 26 * size, y + 20 * size, x + 34 * size, y + 28 * size), CAT_INNER, CAT_DARK, 1.2)
        ell(draw, (x + 28 * size, y + 23 * size, x + 33 * size, y + 27 * size), CAT_PINK)
    else:
        ln(draw, [(x + 31 * size, y + 19 * size), (x + 31 * size, y + 22 * size), (x + 27 * size, y + 24 * size)], CAT_DARK, 1.4 * size)
        ln(draw, [(x + 31 * size, y + 22 * size), (x + 35 * size, y + 24 * size)], CAT_DARK, 1.4 * size)
    # whiskers
    ln(draw, [(x + 32 * size, y + 16 * size), (x + 40 * size, y + 12 * size)], CAT_WHISKER, 1.0 * size)
    ln(draw, [(x + 32 * size, y + 19 * size), (x + 41 * size, y + 20 * size)], CAT_WHISKER, 1.0 * size)


def cat_fly():
    im = new_canvas(CAT_FRAME, CAT_FRAME)
    d = ImageDraw.Draw(im)
    # motion streaks
    ln(d, [(4, 36), (15, 36)], (226, 222, 208, 80), 2)
    ln(d, [(2, 72), (12, 72)], (226, 222, 208, 65), 2)
    # tail and rear legs behind the body
    ln(d, [(28, 48), (18, 42), (9, 35), (7, 23), (14, 18)], CAT_BLACK, 7)
    ln(d, [(27, 46), (18, 40), (11, 33)], CAT_FUR, 2.5)
    poly(d, [(28, 50), (12, 57), (15, 65), (33, 56)], CAT_BLACK, CAT_DARK, 1.2)
    ell(d, (7, 60, 23, 68), CAT_BLACK, CAT_DARK, 1.0)
    ell(d, (8, 61, 13, 65), CAT_FUR)
    # body
    ell(d, (21, 37, 66, 65), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (30, 40, 56, 48), CAT_LIGHT)
    # rear near leg
    poly(d, [(30, 54), (11, 67), (18, 75), (38, 62)], CAT_BLACK, CAT_DARK, 1.2)
    ell(d, (10, 69, 25, 77), CAT_BLACK, CAT_DARK, 1.0)
    # front legs reaching
    poly(d, [(56, 48), (78, 55), (86, 63), (77, 67), (54, 57)], CAT_BLACK, CAT_DARK, 1.2)
    ell(d, (77, 60, 92, 69), CAT_BLACK, CAT_DARK, 1.0)
    poly(d, [(52, 56), (70, 64), (66, 73), (50, 64)], CAT_FUR, CAT_DARK, 1.2)
    # ears behind head
    poly(d, [(61, 34), (60, 14), (72, 29)], CAT_BLACK, CAT_DARK, 1.5)
    poly(d, [(64, 29), (63, 19), (69, 28)], CAT_INNER)
    poly(d, [(78, 29), (86, 11), (92, 35)], CAT_BLACK, CAT_DARK, 1.5)
    poly(d, [(83, 27), (86, 17), (89, 31)], CAT_INNER)
    # head
    ell(d, (59, 27, 92, 61), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (65, 30, 82, 36), CAT_LIGHT)
    cat_face(d, 58, 28, 1.0, open_mouth=True)
    return im


def cat_land():
    im = new_canvas(CAT_FRAME, CAT_FRAME)
    d = ImageDraw.Draw(im)
    # tail curling behind
    ln(d, [(34, 72), (17, 68), (9, 56), (14, 44), (23, 48)], CAT_BLACK, 7)
    ln(d, [(33, 70), (19, 65), (13, 55)], CAT_FUR, 2.5)
    # haunch and body
    ell(d, (22, 48, 65, 88), CAT_DARK, CAT_DARK, 1.5)
    ell(d, (27, 42, 69, 86), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (35, 46, 59, 55), CAT_LIGHT)
    # sitting front legs
    poly(d, [(55, 57), (66, 57), (69, 83), (58, 87)], CAT_FUR, CAT_DARK, 1.8)
    ell(d, (54, 82, 73, 91), CAT_BLACK, CAT_DARK, 1.1)
    ell(d, (56, 84, 60, 87), CAT_LIGHT)
    # toes
    ln(d, [(63, 85), (63, 90)], CAT_DARK, 1)
    ln(d, [(67, 85), (67, 90)], CAT_DARK, 1)
    # ears + head
    poly(d, [(55, 34), (54, 13), (67, 25)], CAT_BLACK, CAT_DARK, 1.6)
    poly(d, [(58, 28), (57, 18), (63, 25)], CAT_INNER)
    poly(d, [(75, 25), (85, 8), (91, 34)], CAT_BLACK, CAT_DARK, 1.6)
    poly(d, [(82, 25), (86, 14), (89, 32)], CAT_INNER)
    ell(d, (52, 22, 89, 58), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (59, 25, 78, 32), CAT_LIGHT)
    cat_face(d, 52, 24, 1.0, open_mouth=False)
    # little landing dust
    ell(d, (12, 87, 30, 92), (230, 221, 193, 110))
    ell(d, (73, 88, 89, 93), (230, 221, 193, 100))
    return im


def cat_scratch():
    im = new_canvas(CAT_FRAME, CAT_FRAME)
    d = ImageDraw.Draw(im)
    ln(d, [(32, 73), (16, 66), (10, 52), (16, 38), (25, 43)], CAT_BLACK, 7)
    ln(d, [(32, 71), (19, 62), (14, 50)], CAT_FUR, 2.5)
    ell(d, (21, 50, 62, 90), CAT_DARK, CAT_DARK, 1.5)
    ell(d, (25, 44, 66, 88), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (33, 48, 56, 58), CAT_LIGHT)
    # raised paw with extended claws
    poly(d, [(57, 58), (76, 42), (85, 48), (68, 68)], CAT_FUR, CAT_DARK, 1.8)
    ell(d, (75, 40, 92, 54), CAT_BLACK, CAT_DARK, 1.4)
    for i, tip in enumerate([(92, 33), (95, 41), (96, 50)]):
        ln(d, [(81 + i * 3, 43), tip], CAT_CLAW, 2.2)
    # ears + head, leaning forward
    poly(d, [(55, 37), (53, 14), (67, 27)], CAT_BLACK, CAT_DARK, 1.6)
    poly(d, [(58, 30), (57, 19), (63, 27)], CAT_INNER)
    poly(d, [(75, 28), (86, 10), (91, 39)], CAT_BLACK, CAT_DARK, 1.6)
    poly(d, [(82, 28), (86, 16), (89, 35)], CAT_INNER)
    ell(d, (52, 24, 91, 62), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (59, 27, 79, 35), CAT_LIGHT)
    cat_face(d, 52, 26, 1.0, open_mouth=True, squint=True)
    # slashes
    for off in (0, 5, 10):
        ln(d, [(69 + off, 14), (84 + off, 10)], (255, 193, 118, 190), 2)
    return im


def cat_run():
    im = new_canvas(CAT_FRAME, CAT_FRAME)
    d = ImageDraw.Draw(im)
    ln(d, [(4, 39), (16, 39)], (226, 222, 208, 85), 2)
    ln(d, [(3, 63), (13, 63)], (226, 222, 208, 70), 2)
    ln(d, [(30, 52), (22, 40), (16, 27), (22, 17), (30, 22)], CAT_BLACK, 7)
    ln(d, [(29, 50), (22, 38), (19, 28)], CAT_FUR, 2.5)
    poly(d, [(28, 52), (16, 64), (25, 71), (35, 58)], CAT_BLACK, CAT_DARK, 1.2)
    ell(d, (14, 66, 30, 74), CAT_BLACK, CAT_DARK, 1.0)
    ell(d, (20, 39, 65, 68), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (28, 42, 56, 51), CAT_LIGHT)
    poly(d, [(48, 58), (61, 72), (70, 68), (57, 52)], CAT_BLACK, CAT_DARK, 1.2)
    ell(d, (64, 64, 80, 72), CAT_BLACK, CAT_DARK, 1.0)
    poly(d, [(48, 46), (68, 35), (78, 40), (56, 54)], CAT_BLACK, CAT_DARK, 1.2)
    ell(d, (72, 34, 87, 43), CAT_BLACK, CAT_DARK, 1.0)
    poly(d, [(60, 35), (58, 16), (70, 29)], CAT_BLACK, CAT_DARK, 1.5)
    poly(d, [(63, 29), (62, 20), (68, 28)], CAT_INNER)
    poly(d, [(78, 30), (86, 12), (91, 36)], CAT_BLACK, CAT_DARK, 1.5)
    poly(d, [(83, 27), (86, 18), (89, 32)], CAT_INNER)
    ell(d, (59, 28, 92, 62), CAT_FUR, CAT_DARK, 2.2)
    ell(d, (65, 31, 82, 37), CAT_LIGHT)
    cat_face(d, 58, 29, 1.0, open_mouth=False, squint=True)
    return im


def dragon_wing(d, frame_open: bool):
    # Wing sits behind the neck and head.
    wing = [(55, 81), (24, 47), (29, 73), (12, 80), (37, 92), (25, 105), (58, 100)]
    poly(d, wing, DRAGON_DARK, DRAGON_DARK, 2)
    poly(d, [(52, 84), (30, 57), (33, 74), (20, 81), (41, 88)], DRAGON_BODY)
    ln(d, [(48, 89), (33, 61)], DRAGON_LIGHT, 2.2)
    ln(d, [(43, 89), (22, 82)], DRAGON_LIGHT, 1.8)
    ln(d, [(45, 93), (32, 102)], DRAGON_LIGHT, 1.8)


def dragon_frame(frame_open: bool):
    im = new_canvas(DRAGON_FRAME, DRAGON_FRAME)
    d = ImageDraw.Draw(im)
    dragon_wing(d, frame_open)
    # neck / body sweeping up from bottom left
    poly(d, [(26, 119), (36, 103), (47, 86), (62, 75), (82, 70), (94, 82), (83, 99), (74, 119)], DRAGON_BODY, DRAGON_DARK, 2.4)
    ell(d, (52, 90, 85, 117), DRAGON_BELLY, DRAGON_DARK, 1.6)
    for y in (96, 102, 108):
        ln(d, [(57, y), (79, y + 4)], DRAGON_GOLD, 1.2)
    # back spikes
    for x, y in [(43, 92), (49, 84), (57, 78)]:
        poly(d, [(x, y), (x - 8, y - 1), (x - 2, y + 8)], DRAGON_GOLD, DRAGON_DARK, 1.0)
    # horns
    poly(d, [(70, 49), (54, 18), (77, 29), (85, 46)], DRAGON_HORN, DRAGON_DARK, 1.8)
    poly(d, [(86, 44), (80, 12), (101, 27), (103, 48)], DRAGON_HORN, DRAGON_DARK, 1.8)
    ln(d, [(71, 43), (61, 25)], (207, 167, 104, 255), 2)
    ln(d, [(92, 41), (90, 22)], (207, 167, 104, 255), 2)
    # ear fin
    poly(d, [(62, 53), (46, 45), (50, 62), (61, 68)], DRAGON_LIGHT, DRAGON_DARK, 1.4)
    # upper head and neck crest
    ell(d, (58, 36, 114, 86), DRAGON_BODY, DRAGON_DARK, 2.6)
    ell(d, (82, 45, 115, 76), DRAGON_LIGHT, DRAGON_DARK, 1.8)
    ell(d, (65, 43, 94, 50), DRAGON_LIGHT)
    # brow ridge
    ln(d, [(80, 47), (98, 53)], DRAGON_DARK, 4)
    # eye
    ell(d, (85, 50, 101, 65), DRAGON_WHITE, DRAGON_DARK, 1.4)
    ell(d, (91, 52, 100, 65), DRAGON_GOLD)
    ell(d, (95, 54, 98, 63), (32, 22, 42, 255))
    ell(d, (93, 53, 96, 56), DRAGON_WHITE)
    # nostril
    ell(d, (105, 54, 110, 58), DRAGON_DARK)
    # mouth line or open jaw
    if frame_open:
        poly(d, [(87, 68), (114, 70), (110, 92), (88, 86)], DRAGON_DARK, DRAGON_DARK, 2)
        poly(d, [(89, 73), (111, 75), (108, 88), (91, 83)], DRAGON_MOUTH)
        ell(d, (94, 77, 108, 87), DRAGON_GLOW)
        ell(d, (99, 80, 108, 86), DRAGON_FLAME)
        # top teeth
        for x in (91, 97, 103):
            poly(d, [(x, 71), (x + 4, 71), (x + 2, 78)], DRAGON_WHITE)
        # lower teeth
        for x in (94, 101):
            poly(d, [(x, 84), (x + 3, 84), (x + 1, 78)], DRAGON_WHITE)
        # little sparks
        ell(d, (111, 76, 116, 81), DRAGON_FLAME)
        ell(d, (114, 86, 118, 90), DRAGON_GLOW)
    else:
        ln(d, [(93, 69), (110, 72)], DRAGON_DARK, 3, joint="curve")
        ln(d, [(97, 74), (105, 75)], DRAGON_MOUTH, 2)
    # cheek plate
    ln(d, [(80, 70), (88, 78), (98, 76)], DRAGON_GOLD, 1.8)
    ell(d, (76, 73, 82, 79), DRAGON_GOLD)
    # belly / chest highlight
    ell(d, (44, 95, 59, 109), DRAGON_LIGHT)
    return im


def main():
    frames = [cat_fly(), cat_land(), cat_scratch(), cat_run()]
    save_frames("cat_sheet.png", frames, CAT_FRAME, CAT_FRAME)
    frames = [dragon_frame(False), dragon_frame(True)]
    save_frames("dragon_sheet.png", frames, DRAGON_FRAME, DRAGON_FRAME)


if __name__ == "__main__":
    main()