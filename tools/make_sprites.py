#!/usr/bin/env python3
"""Draws every sprite of the game into assets/ (needs Pillow).

Sprites are drawn at one third of screen resolution and shown 3x larger.
Animations are horizontal strips of equally sized frames.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets"

PALETTE = {
    ".": (0, 0, 0, 0),
    "k": (24, 18, 14, 255),     # outline
    "h": (110, 68, 34, 255),    # hat
    "H": (150, 98, 50, 255),    # hat light
    "b": (58, 34, 18, 255),     # hat band, boots
    "s": (228, 176, 128, 255),  # skin
    "S": (180, 128, 92, 255),   # skin shade, stubble
    "j": (126, 74, 36, 255),    # jacket
    "J": (164, 104, 52, 255),   # jacket light
    "w": (222, 208, 164, 255),  # shirt
    "t": (148, 128, 80, 255),   # trousers
    "g": (196, 150, 70, 255),   # satchel
}


def grid(rows):
    width = len(rows[0])
    assert all(len(row) == width for row in rows), [len(row) for row in rows]
    image = Image.new("RGBA", (width, len(rows)))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            image.putpixel((x, y), PALETTE[key])
    return image


def strip(frames):
    width, height = frames[0].size
    sheet = Image.new("RGBA", (width * len(frames), height))
    for i, frame in enumerate(frames):
        sheet.paste(frame, (i * width, 0))
    return sheet


# Explorer, facing right: fedora, leather jacket, satchel.
BODY = [
    "................",
    "......kkkk......",
    ".....kHHHhk.....",
    ".....khhhhk.....",
    ".....kbbbbk.....",
    "..kkkhhhhhhkkk..",
    "..kHHHHhhhhhhk..",
    "...kkkssssskk...",
    ".....kssksk.....",
    ".....kSSSSk.....",
    "....kjkwwkjk....",
    "...kJjbwwwjjk...",
    "...kJjjbwjjjk...",
    "...ksjjjbjjsk...",
    "....kgggbbbk....",
    "....kgggkttk....",
]
LEGS_IDLE = [
    "....kttk.kttk...",
    "....kttk.kttk...",
    "....kbbk.kbbk...",
    "....kbbbkkbbbk..",
]
LEGS_A = [
    "...kttk...kttk..",
    "..kttk.....kttk.",
    "..kbbk.....kbbk.",
    "..kkk......kbbbk",
]
LEGS_B = [
    ".....kttkttk....",
    ".....kttkttk....",
    ".....kbbkbbk....",
    ".....kbbbkbbk...",
]


def explorer():
    frames = [grid(BODY + legs) for legs in (LEGS_IDLE, LEGS_A, LEGS_IDLE, LEGS_B)]
    return strip(frames)


def fallen():
    """Two frames: the knees give way, then flat on the back with the hat off."""
    size = (32, 24)
    buckling = Image.new("RGBA", size)
    knees = grid(BODY + ["...kttkkkttk....", "...kbbbkkbbbk..."])
    top = size[1] - knees.height
    # The head and hat slump forward, further than the hips.
    for box, lean in (((0, 0, 16, 10), 4), ((0, 10, 16, 14), 2), ((0, 14, 16, knees.height), 0)):
        part = knees.crop(box)
        buckling.paste(part, (8 + lean, top + box[1] + (1 if lean else 0)), part)

    lying = Image.new("RGBA", size)
    head = ["......kkkk......", ".....kbbbbk.....", ".....kssssk....."]
    body = grid(head + BODY[8:] + LEGS_IDLE).transpose(Image.ROTATE_90)
    body = body.crop(body.getbbox())
    lying.paste(body, (1, size[1] - body.height), body)
    hat = grid(BODY[:7])
    hat = hat.crop(hat.getbbox())
    lying.paste(hat, (size[0] - hat.width, size[1] - hat.height), hat)
    return strip([buckling, lying])


def crit():
    """Four frames of a golden star bursting outwards."""
    frames = []
    white, yellow, orange = (255, 252, 224, 255), (255, 208, 60, 255), (236, 112, 36, 255)
    for reach, hollow in ((6, 0), (10, 0), (12, 4), (12, 8)):
        image = Image.new("RGBA", (27, 27))
        d = ImageDraw.Draw(image)
        for dx, dy, scale in ((1, 0, 1), (-1, 0, 1), (0, 1, 1), (0, -1, 1),
                              (1, 1, 0.65), (-1, 1, 0.65), (1, -1, 0.65), (-1, -1, 0.65)):
            tip = (13 + round(dx * reach * scale), 13 + round(dy * reach * scale))
            root = (13 + round(dx * hollow * scale), 13 + round(dy * hollow * scale))
            d.line([root, tip], fill=orange, width=3 if scale == 1 else 1)
            d.line([root, ((root[0] + tip[0]) // 2, (root[1] + tip[1]) // 2)], fill=yellow,
                   width=3 if scale == 1 else 1)
        if not hollow:
            d.polygon([(13, 7), (19, 13), (13, 19), (7, 13)], fill=yellow)
            d.polygon([(13, 10), (16, 13), (13, 16), (10, 13)], fill=white)
        frames.append(image)
    return strip(frames)


def relic():
    """A plain gold coin, the currency. Saved at twice the size for text."""
    image = Image.new("RGBA", (9, 9))
    d = ImageDraw.Draw(image)
    gold, dark, light = (240, 190, 50, 255), (150, 100, 24, 255), (255, 236, 150, 255)
    d.ellipse([0, 0, 8, 8], fill=gold, outline=dark)
    # A raised rim, lit from the upper left, around a stamped bar.
    d.arc([1, 1, 7, 7], 150, 300, fill=light)
    d.line([(4, 3), (4, 5)], fill=dark)
    d.line([(3, 3), (3, 5)], fill=light)
    return image.resize((18, 18), Image.NEAREST)


def core_icon():
    """The core's gem, small enough to sit in a line of text."""
    image = Image.new("RGBA", (9, 9))
    d = ImageDraw.Draw(image)
    d.polygon([(4, 0), (8, 4), (4, 8), (0, 4)], fill=(80, 220, 200, 255), outline=INK)
    d.line([(4, 1), (2, 3)], fill=(230, 255, 250, 255))
    return image.resize((18, 18), Image.NEAREST)


STONE = (122, 128, 106, 255)
STONE_DARK = (74, 80, 66, 255)
STONE_LIGHT = (160, 166, 136, 255)
INK = (28, 30, 24, 255)
MOSS = (70, 118, 46, 255)
MOSS_LIGHT = (112, 160, 58, 255)
GOLD = (222, 176, 56, 255)
GOLD_DARK = (156, 110, 32, 255)


def speckle(image, colors, amount, seed):
    """Scatters pixels of the given colors over the stone parts."""
    rng = random.Random(seed)
    for y in range(image.height):
        for x in range(image.width):
            if image.getpixel((x, y)) == STONE and rng.random() < amount:
                image.putpixel((x, y), rng.choice(colors))


def guardian_frame(eye, glow, mouth_open):
    image = Image.new("RGBA", (34, 34))
    d = ImageDraw.Draw(image)
    body = [(9, 5), (24, 5), (31, 12), (31, 25), (25, 32), (8, 32), (2, 25), (2, 12)]
    d.polygon(body, fill=STONE, outline=INK)
    d.line([(9, 6), (24, 6)], fill=STONE_LIGHT)
    d.line([(3, 13), (3, 24)], fill=STONE_LIGHT)
    d.line([(30, 13), (30, 24), (25, 31), (9, 31)], fill=STONE_DARK)
    speckle(image, [STONE_DARK, STONE_LIGHT], 0.14, 3)
    # Golden headdress.
    for x, top in ((8, 3), (12, 1), (16, 0), (20, 1), (24, 3)):
        d.rectangle([x, top, x + 1, 7], fill=GOLD, outline=None)
    d.rectangle([6, 7, 27, 9], fill=GOLD, outline=INK)
    d.rectangle([15, 7, 18, 9], fill=(60, 200, 170, 255))
    # Brow and eyes.
    d.rectangle([6, 11, 27, 13], fill=STONE_DARK, outline=INK)
    for x in (9, 20):
        d.rectangle([x, 14, x + 4, 18], fill=INK)
        d.rectangle([x + 1, 15, x + 3, 17], fill=eye)
        if glow:
            d.point([(x - 1, 16), (x + 5, 16), (x + 2, 19)], fill=eye)
    d.rectangle([16, 15, 17, 21], fill=STONE_LIGHT)
    # Mouth with stone teeth.
    bottom = 29 if mouth_open else 27
    d.rectangle([10, 23, 23, bottom], fill=INK)
    for x in range(11, 23, 3):
        d.rectangle([x, 24, x + 1, 24], fill=STONE_LIGHT)
        d.rectangle([x, bottom - 1, x + 1, bottom - 1], fill=STONE_LIGHT)
    # Moss and cracks.
    for x, y in ((3, 22), (4, 23), (3, 24), (4, 24), (5, 25), (26, 10), (27, 11), (28, 11), (29, 13)):
        image.putpixel((x, y), MOSS)
    for x, y in ((4, 22), (27, 10), (5, 26)):
        image.putpixel((x, y), MOSS_LIGHT)
    d.line([(28, 20), (26, 23), (27, 26)], fill=INK)
    return image


def silhouette(image):
    white = Image.new("RGBA", image.size, (255, 255, 255, 255))
    white.putalpha(image.getchannel("A"))
    return white


def guardian():
    """Frames: calm, winding up, enraged, enraged winding up, hit flash."""
    green, green_hot = (80, 220, 140, 255), (190, 255, 210, 255)
    red, red_hot = (232, 60, 40, 255), (255, 190, 90, 255)
    frames = [
        guardian_frame(green, False, False),
        guardian_frame(green_hot, True, True),
        guardian_frame(red, False, False),
        guardian_frame(red_hot, True, True),
    ]
    frames.append(silhouette(frames[0]))
    return strip(frames)


def fist():
    image = Image.new("RGBA", (12, 12))
    d = ImageDraw.Draw(image)
    d.rounded_rectangle([0, 0, 11, 11], radius=3, fill=STONE, outline=INK)
    d.line([(2, 1), (9, 1)], fill=STONE_LIGHT)
    d.line([(2, 10), (9, 10)], fill=STONE_DARK)
    for x in (3, 6, 8):
        d.line([(x, 6), (x, 9)], fill=STONE_DARK)
    d.rectangle([1, 3, 3, 4], fill=MOSS)
    return image


def boulder():
    frames = []
    for turn in range(4):
        image = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(image)
        d.ellipse([1, 1, 30, 30], fill=STONE, outline=INK)
        d.arc([3, 3, 28, 28], 180, 290, fill=STONE_LIGHT, width=2)
        d.arc([3, 3, 28, 28], 0, 110, fill=STONE_DARK, width=3)
        speckle(image, [STONE_DARK, STONE_LIGHT], 0.18, 7)
        base = turn * math.pi / 2
        for offset, distance, size, color in ((0.0, 7, 3, STONE_DARK), (2.3, 9, 3, MOSS), (4.2, 8, 2, STONE_DARK)):
            x = 15.5 + math.cos(base + offset) * distance
            y = 15.5 + math.sin(base + offset) * distance
            d.ellipse([x - size, y - size, x + size, y + size], fill=color)
        d.line([(10, 15), (15, 18), (14, 23)], fill=INK)
        frames.append(image)
    return strip(frames)


def dust():
    frames = []
    for i in range(4):
        image = Image.new("RGBA", (20, 20))
        d = ImageDraw.Draw(image)
        alpha = 220 - i * 50
        spread, size = 2 + i * 2, 4 - i * 0.6
        for dx, dy in ((-1, 0.4), (1, 0.3), (0, -1)):
            x, y = 10 + dx * spread, 10 + dy * spread
            d.ellipse([x - size, y - size, x + size, y + size], fill=(176, 154, 108, alpha))
            d.point((x - 1, y - 1), fill=(214, 196, 150, alpha))
        frames.append(image)
    return strip(frames)


def slam():
    """Shockwave of 130 screen pixels radius: 87 art pixels across."""
    frames = []
    size, center = 88, 44
    for i in range(6):
        image = Image.new("RGBA", (size, size))
        d = ImageDraw.Draw(image)
        progress = (i + 1) / 6
        radius = 43 * progress
        alpha = int(255 * (1 - progress * 0.75))
        box = [center - radius, center - radius, center + radius, center + radius]
        d.ellipse(box, outline=(255, 228, 150, alpha), width=max(1, 5 - i))
        rng = random.Random(11)
        for ray in range(9):
            angle = math.tau * ray / 9 + 0.3
            points = [(center, center)]
            for step in (0.35, 0.65, 0.95):
                bend = angle + rng.uniform(-0.2, 0.2)
                points.append((center + math.cos(bend) * 43 * step, center + math.sin(bend) * 43 * step))
            d.line(points[1:], fill=(20, 14, 8, alpha))
            x = center + math.cos(angle) * radius
            y = center + math.sin(angle) * radius
            d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=(176, 154, 108, alpha))
        frames.append(image)
    return strip(frames)


def debris():
    """Rubble of 90 screen pixels radius: 60 art pixels across."""
    frames = []
    size, center = 64, 32
    for i in range(6):
        image = Image.new("RGBA", (size, size))
        d = ImageDraw.Draw(image)
        progress = (i + 1) / 6
        alpha = int(255 * (1 - progress * 0.7))
        cloud = 30 * (0.5 + 0.5 * progress)
        d.ellipse([center - cloud, center - cloud, center + cloud, center + cloud],
                  fill=(176, 154, 108, alpha // 3))
        for rock in range(10):
            angle = math.tau * rock / 10
            x = center + math.cos(angle) * 28 * progress
            y = center + math.sin(angle) * 28 * progress - math.sin(progress * math.pi) * 10
            half = 3 - i // 2
            d.rectangle([x - half, y - half, x + half, y + half],
                        fill=STONE[:3] + (alpha,), outline=INK[:3] + (alpha,))
        frames.append(image)
    return strip(frames)


def spark():
    frames = []
    for i in range(3):
        image = Image.new("RGBA", (15, 15))
        d = ImageDraw.Draw(image)
        inner, outer = 1 + i * 2, 4 + i * 1.5
        for ray in range(8):
            angle = math.tau * ray / 8
            d.line([(7 + math.cos(angle) * inner, 7 + math.sin(angle) * inner),
                    (7 + math.cos(angle) * outer, 7 + math.sin(angle) * outer)],
                   fill=(255, 240, 180, 255 - i * 70))
        frames.append(image)
    return strip(frames)


def torch():
    frames = []
    for i, (lean, height) in enumerate(((0, 0), (1, 1), (-1, 0), (0, 2))):
        image = Image.new("RGBA", (10, 18))
        d = ImageDraw.Draw(image)
        d.rectangle([4, 10, 5, 17], fill=(100, 62, 30, 255))
        d.rectangle([2, 9, 7, 10], fill=GOLD_DARK)
        d.polygon([(2, 8), (4 + lean, 1 + height), (5 + lean, 1 + height), (7, 8)], fill=(232, 100, 28, 255))
        d.ellipse([2, 4, 7, 9], fill=(232, 100, 28, 255))
        d.ellipse([3, 6, 6, 9], fill=(255, 208, 70, 255))
        frames.append(image)
    return strip(frames)


def background():
    """Whole screen: jungle around a mossy stone floor with a sun carving."""
    rng = random.Random(5)
    image = Image.new("RGBA", (320, 180), (14, 34, 22, 255))
    d = ImageDraw.Draw(image)
    left, top, right, bottom = 7, 20, 312, 172
    d.rectangle([left, top, right, bottom], fill=(40, 40, 28, 255))
    tile_w, tile_h = (right - left + 1) / 12, (bottom - top + 1) / 6
    for column in range(12):
        for row in range(6):
            x0, y0 = int(left + column * tile_w), int(top + row * tile_h)
            x1, y1 = int(left + (column + 1) * tile_w) - 2, int(top + (row + 1) * tile_h) - 2
            shade = rng.choice((0.9, 0.96, 1.0, 1.06))
            d.rectangle([x0, y0, x1, y1], fill=(int(68 * shade), int(66 * shade), int(48 * shade), 255))
            d.line([(x0, y0), (x1, y0)], fill=(84, 82, 60, 255))
            for _ in range(14):
                d.point((rng.randint(x0, x1), rng.randint(y0, y1)), fill=(54, 52, 38, 255))
            if rng.random() < 0.2:
                for _ in range(30):
                    d.point((x0 + abs(int(rng.gauss(0, 4))), y1 - abs(int(rng.gauss(0, 3)))), fill=(58, 92, 38, 255))
            if rng.random() < 0.15:
                x, y = rng.randint(x0 + 4, x1 - 6), rng.randint(y0 + 2, y1 - 8)
                d.line([(x, y), (x - 2, y + 3), (x + 2, y + 6)], fill=(30, 28, 20, 255))
    center = ((left + right) // 2, (top + bottom) // 2)
    carving = (112, 94, 48, 255)
    for radius in (30, 18, 17):
        d.ellipse([center[0] - radius, center[1] - radius, center[0] + radius, center[1] + radius], outline=carving)
    for ray in range(12):
        angle = math.tau * ray / 12
        d.line([(center[0] + math.cos(angle) * 20, center[1] + math.sin(angle) * 20),
                (center[0] + math.cos(angle) * 28, center[1] + math.sin(angle) * 28)], fill=carving)
    d.rectangle([left - 2, top - 2, right + 2, bottom + 2], outline=(74, 80, 66, 255), width=2)
    greens = ((26, 70, 34, 255), (40, 96, 42, 255), (58, 124, 48, 255))
    spots = [(x, 179) for x in range(0, 320, 9)]
    spots += [(x, y) for y in range(20, 180, 10) for x in (1, 318)]
    spots += [(x, 1) for x in (0, 8, 310, 318)]
    for x, y in spots:
        for _ in range(3):
            cx, cy = x + rng.randint(-3, 3), y + rng.randint(-2, 2)
            color = rng.choice(greens)
            d.ellipse([cx - 4, cy - 2, cx + 4, cy + 2], fill=color)
            d.line([(cx - 3, cy), (cx + 3, cy)], fill=greens[2])
    return image


OLD_MAN_PALETTE = {
    "W": (232, 232, 224, 255),  # hair and beard
    "G": (176, 176, 168, 255),  # beard shade
    "r": (112, 54, 62, 255),    # robe
    "R": (146, 76, 80, 255),    # robe light
    "c": (128, 90, 48, 255),    # cane
}
PALETTE.update(OLD_MAN_PALETTE)

OLD_MAN = [
    "................",
    "................",
    "......kkkk......",
    ".....kssssk.....",
    "....kWssssWk....",
    "....kWkssksk....",
    "....kWssSssWk.c.",
    "....kWWWWWWWkccc",
    "...kkWWWWWWkkkc.",
    "..kRrkWWWWkrrkc.",
    "..kRrrkGGkrrrkc.",
    "..kRrrrkkrrrrsc.",
    "..kRrbbbbbbrrkc.",
    "..kRrrrrrrrrk.c.",
    "..kRrrrrrrrrk.c.",
    ".kRrrrrrrrrrrkc.",
    ".kRrrrrrrrrrrkc.",
    ".krrrrrrrrrrrkc.",
    "..kkbbkkkkbbk.c.",
    "................",
]


def old_man():
    """Two frames: standing, and breathing with the head one pixel lower."""
    still = grid(OLD_MAN)
    breathing = still.copy()
    head = still.crop((0, 0, 13, 9))
    breathing.paste((0, 0, 0, 0), (0, 0, 13, 9))
    breathing.alpha_composite(head, (0, 1))
    return strip([still, breathing])


def campfire():
    frames = []
    for lean, height in ((0, 0), (1, 2), (-1, 1), (0, 3)):
        image = Image.new("RGBA", (20, 20))
        d = ImageDraw.Draw(image)
        d.line([(3, 18), (16, 14)], fill=(100, 62, 30, 255), width=2)
        d.line([(3, 14), (16, 18)], fill=(74, 46, 22, 255), width=2)
        d.polygon([(5, 14), (9 + lean, 1 + height), (11 + lean, 6), (14, 14)], fill=(232, 100, 28, 255))
        d.ellipse([5, 8, 14, 16], fill=(232, 100, 28, 255))
        d.ellipse([7, 11, 12, 16], fill=(255, 208, 70, 255))
        for x in range(1, 19, 4):
            d.rectangle([x, 17, x + 2, 19], fill=STONE_DARK, outline=INK)
        frames.append(image)
    return strip(frames)


def camp():
    """The safe clearing outside: tent, path, and the temple entrance."""
    rng = random.Random(9)
    image = Image.new("RGBA", (320, 180), (46, 86, 44, 255))
    d = ImageDraw.Draw(image)
    for _ in range(2600):
        x, y = rng.randrange(320), rng.randrange(180)
        d.line([(x, y), (x, y - 1)], fill=rng.choice(((58, 108, 48, 255), (36, 70, 36, 255), (74, 128, 52, 255))))
    # Dirt path from the clearing to the door.
    path = [(150, 140), (190, 128), (225, 112), (248, 92), (250, 74)]
    d.line(path, fill=(118, 94, 58, 255), width=18, joint="curve")
    for x, y in path:
        d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=(118, 94, 58, 255))
    for _ in range(500):
        x, y = rng.randrange(140, 262), rng.randrange(70, 152)
        if image.getpixel((x, y)) == (118, 94, 58, 255):
            d.point((x, y), fill=rng.choice(((98, 78, 48, 255), (140, 114, 74, 255))))
    # Stepped temple facade with a dark doorway.
    for half, top, bottom in ((54, 46, 75), (40, 26, 46), (24, 10, 26)):
        d.rectangle([250 - half, top, 250 + half, bottom], fill=STONE, outline=INK)
        d.line([(251 - half, top + 1), (249 + half, top + 1)], fill=STONE_LIGHT)
        for y in range(top + 7, bottom, 7):
            d.line([(251 - half, y), (249 + half, y)], fill=STONE_DARK)
            for x in range(250 - half + 6 + (y % 2) * 6, 250 + half, 14):
                d.line([(x, y - 6), (x, y)], fill=STONE_DARK)
    d.rectangle([236, 47, 264, 75], fill=(8, 8, 6, 255), outline=GOLD_DARK)
    d.rectangle([232, 42, 268, 47], fill=GOLD, outline=INK)
    d.ellipse([245, 14, 255, 24], fill=GOLD, outline=INK)
    for x in (210, 214, 284, 289, 228, 272):
        length = rng.randint(14, 28)
        d.line([(x, 46), (x + rng.randint(-2, 2), 46 + length)], fill=MOSS, width=1)
        for y in range(48, 46 + length, 5):
            d.point([(x - 1, y), (x + 1, y + 2)], fill=MOSS_LIGHT)
    # Tent.
    d.polygon([(28, 92), (52, 58), (76, 92)], fill=(176, 148, 96, 255), outline=INK)
    d.polygon([(44, 92), (52, 68), (60, 92)], fill=(48, 34, 20, 255), outline=INK)
    d.line([(52, 58), (52, 52)], fill=(100, 62, 30, 255))
    # Supply crate and a log to sit on.
    d.rectangle([80, 84, 92, 94], fill=(128, 90, 48, 255), outline=INK)
    d.line([(81, 85), (91, 93)], fill=(90, 62, 32, 255))
    d.rounded_rectangle([108, 130, 132, 137], radius=3, fill=(100, 62, 30, 255), outline=INK)
    # Jungle all around.
    greens = ((20, 56, 30, 255), (32, 82, 36, 255), (52, 116, 46, 255))
    spots = [(x, y) for x in range(0, 320, 8) for y in (2, 12, 176) if not 192 < x < 308]
    spots += [(x, y) for y in range(20, 180, 8) for x in (2, 317)]
    spots += [(x, 24) for x in range(0, 190, 11)] + [(x, 2) for x in range(196, 320, 9)]
    for x, y in spots:
        for _ in range(3):
            cx, cy = x + rng.randint(-4, 4), y + rng.randint(-3, 3)
            d.ellipse([cx - 6, cy - 4, cx + 6, cy + 4], fill=rng.choice(greens))
            d.line([(cx - 4, cy), (cx + 4, cy)], fill=greens[2])
    return image


def fullscreen_icon():
    """Four corner brackets. Saved already scaled, as buttons do not scale icons."""
    image = Image.new("RGBA", (11, 11))
    d = ImageDraw.Draw(image)
    for x, dx in ((0, 1), (10, -1)):
        for y, dy in ((0, 1), (10, -1)):
            d.line([(x, y), (x + 3 * dx, y)], fill=(240, 232, 200, 255))
            d.line([(x, y), (x, y + 3 * dy)], fill=(240, 232, 200, 255))
            d.line([(x + dx, y + dy), (x + 3 * dx, y + dy)], fill=INK)
            d.line([(x + dx, y + dy), (x + dx, y + 3 * dy)], fill=INK)
    return image.resize((33, 33), Image.NEAREST)


BARK = (84, 62, 52, 255)
BARK_DARK = (52, 38, 34, 255)
BARK_LIGHT = (116, 90, 74, 255)
GHOST = (176, 224, 232, 255)


def hollow_tree():
    image = Image.new("RGBA", (48, 56))
    d = ImageDraw.Draw(image)
    for points in ([(19, 24), (8, 14), (2, 15)], [(10, 16), (7, 5)], [(29, 24), (40, 13), (46, 15)],
                   [(38, 15), (42, 3)], [(24, 18), (22, 6), (16, 1)], [(23, 8), (30, 2)]):
        d.line(points, fill=BARK, width=3)
    d.polygon([(16, 18), (32, 18), (34, 44), (44, 55), (32, 50), (26, 55), (22, 50), (12, 55),
               (6, 54), (15, 44)], fill=BARK, outline=INK)
    for x, top, bottom in ((19, 22, 46), (28, 20, 34), (30, 40, 50)):
        d.line([(x, top), (x - 1, bottom)], fill=BARK_DARK)
    d.line([(17, 20), (16, 42)], fill=BARK_LIGHT)
    for x in (19, 26):
        d.ellipse([x, 26, x + 4, 31], fill=INK)
        d.point([(x + 2, 28), (x + 2, 29)], fill=GHOST)
    d.ellipse([20, 34, 28, 45], fill=INK)
    return image


def ghost():
    """Two frames: her hem sways."""
    frames = []
    for sway in (0, 1):
        image = Image.new("RGBA", (24, 32))
        d = ImageDraw.Draw(image)
        d.polygon([(8, 10), (16, 10), (21, 29 - sway), (17, 26), (14, 31), (11, 26), (7, 30 + sway),
                   (3, 27)], fill=GHOST[:3] + (210,))
        d.ellipse([6, 2, 17, 14], fill=(224, 244, 246, 235))
        d.polygon([(6, 6), (3, 20), (8, 13)], fill=(120, 170, 190, 220))
        d.polygon([(17, 6), (21, 20), (16, 13)], fill=(120, 170, 190, 220))
        for x in (8, 13):
            d.rectangle([x, 7, x + 1, 9], fill=INK)
        d.rectangle([11, 11, 12, 12], fill=INK)
        d.line([(8, 16), (3, 21 + sway)], fill=GHOST, width=2)
        d.line([(16, 16), (21, 21 - sway)], fill=GHOST, width=2)
        frames.append(image)
    return strip(frames)


def lantern():
    image = Image.new("RGBA", (14, 18))
    d = ImageDraw.Draw(image)
    d.arc([3, 0, 10, 7], 180, 360, fill=GOLD_DARK)
    d.rectangle([2, 4, 11, 6], fill=(50, 46, 60, 255), outline=INK)
    d.rectangle([3, 6, 10, 14], fill=(96, 40, 130, 255), outline=INK)
    d.ellipse([5, 8, 8, 12], fill=(214, 150, 255, 255))
    d.rectangle([2, 14, 11, 16], fill=(50, 46, 60, 255), outline=INK)
    return image


def thorns():
    image = Image.new("RGBA", (22, 22))
    d = ImageDraw.Draw(image)
    rng = random.Random(4)
    for _ in range(16):
        a = (rng.randint(2, 19), rng.randint(2, 19))
        b = (rng.randint(2, 19), rng.randint(2, 19))
        d.line([a, b], fill=rng.choice((BARK, BARK_DARK, (70, 92, 48, 255))), width=2)
        d.point(a, fill=(220, 210, 180, 255))
    return image


def core():
    frames = []
    for glow in (0, 1):
        image = Image.new("RGBA", (16, 16))
        d = ImageDraw.Draw(image)
        d.ellipse([1 - glow, 1 - glow, 14 + glow, 14 + glow], fill=(80, 220, 200, 70))
        d.polygon([(8, 2), (13, 8), (8, 14), (3, 8)], fill=(80, 220, 200, 255), outline=INK)
        d.line([(8, 4), (5, 8)], fill=(230, 255, 250, 255))
        frames.append(image)
    return strip(frames)


def haunted_floor(seed, border):
    """Dead grass, fallen leaves, graves and bare trees around a clearing."""
    rng = random.Random(seed)
    image = Image.new("RGBA", (320, 180), (30, 30, 46, 255))
    d = ImageDraw.Draw(image)
    for _ in range(3000):
        x, y = rng.randrange(320), rng.randrange(180)
        d.line([(x, y), (x, y - 1)], fill=rng.choice(((44, 46, 62, 255), (22, 22, 34, 255), (58, 52, 70, 255))))
    for _ in range(220):
        x, y = rng.randrange(320), rng.randrange(20, 180)
        d.point([(x, y), (x + 1, y)], fill=rng.choice(((112, 70, 44, 255), (90, 60, 80, 255))))
    for x in range(0, 320, border):
        top = rng.randint(2, 12)
        d.line([(x, 20), (x + rng.randint(-2, 2), top)], fill=(14, 12, 20, 255), width=3)
        for dy in (6, 11):
            d.line([(x, 20 - dy), (x + rng.choice((-7, 7)), 20 - dy - 5)], fill=(14, 12, 20, 255))
    for x, y in ((14, 40), (16, 150), (300, 60), (296, 160), (60, 172), (250, 26)):
        d.rounded_rectangle([x - 4, y - 7, x + 4, y + 3], radius=3, fill=(92, 94, 108, 255), outline=INK)
        d.line([(x, y - 5), (x, y)], fill=(54, 56, 70, 255))
        d.line([(x - 2, y - 3), (x + 2, y - 3)], fill=(54, 56, 70, 255))
    return image


def forest_arena():
    image = haunted_floor(21, 17)
    d = ImageDraw.Draw(image)
    d.ellipse([168, 70, 232, 124], outline=(60, 46, 60, 255), width=2)
    rng = random.Random(2)
    for ray in range(10):
        angle = math.tau * ray / 10
        points = [(200 + math.cos(angle) * r + rng.randint(-4, 4), 97 + math.sin(angle) * r * 0.8 + rng.randint(-4, 4))
                  for r in (30, 48, 66)]
        d.line(points, fill=(54, 40, 48, 255), width=2)
    return image


def forest_camp():
    image = haunted_floor(33, 14)
    d = ImageDraw.Draw(image)
    d.line([(150, 140), (190, 128), (225, 112), (248, 92), (250, 74)], fill=(70, 58, 68, 255), width=16, joint="curve")
    # A huge hollow trunk is the way in.
    d.polygon([(222, 0), (280, 0), (276, 58), (296, 78), (268, 74), (262, 76), (238, 76), (232, 74),
               (206, 78), (226, 58)], fill=BARK, outline=INK)
    for x in (230, 242, 262, 272):
        d.line([(x, 2), (x - 1, 62)], fill=BARK_DARK, width=2)
    d.ellipse([237, 40, 263, 82], fill=(8, 6, 14, 255))
    d.rectangle([237, 62, 263, 76], fill=(8, 6, 14, 255))
    for x in (244, 254):
        d.rectangle([x, 26, x + 2, 29], fill=GHOST)
    d.polygon([(28, 92), (52, 58), (76, 92)], fill=(92, 80, 104, 255), outline=INK)
    d.polygon([(44, 92), (52, 68), (60, 92)], fill=(20, 16, 30, 255), outline=INK)
    d.rounded_rectangle([108, 130, 132, 137], radius=3, fill=BARK, outline=INK)
    return image


def door():
    """An open stone doorway, with the night forest behind it."""
    image = Image.new("RGBA", (24, 22))
    d = ImageDraw.Draw(image)
    d.rectangle([0, 0, 23, 21], fill=STONE, outline=INK)
    d.line([(1, 1), (22, 1)], fill=STONE_LIGHT)
    d.rectangle([5, 5, 18, 21], fill=(30, 30, 46, 255), outline=INK)
    d.line([(9, 20), (9, 10), (7, 8)], fill=(14, 12, 20, 255))
    d.line([(15, 20), (15, 12), (17, 9)], fill=(14, 12, 20, 255))
    d.rectangle([10, 1, 13, 4], fill=GOLD, outline=GOLD_DARK)
    for x, y in ((2, 8), (2, 9), (3, 9), (21, 15), (20, 15), (21, 16)):
        image.putpixel((x, y), MOSS)
    return image


def menu_icon():
    """Three bars. Saved already scaled, like the full screen icon."""
    image = Image.new("RGBA", (11, 11))
    d = ImageDraw.Draw(image)
    for y in (1, 5, 9):
        d.line([(0, y), (10, y)], fill=(240, 232, 200, 255))
        d.line([(1, y + 1), (10, y + 1)], fill=INK)
    return image.resize((33, 33), Image.NEAREST)


def dummy():
    """A straw training dummy on a wooden post, with a painted target."""
    image = Image.new("RGBA", (16, 22))
    d = ImageDraw.Draw(image)
    wood, wood_dark = (122, 82, 44, 255), (82, 52, 28, 255)
    straw, straw_dark = (214, 178, 92, 255), (166, 130, 60, 255)
    d.rectangle([7, 12, 8, 20], fill=wood)
    d.line([(4, 21), (11, 21)], fill=wood_dark)
    d.line([(1, 9), (14, 9)], fill=wood_dark)
    d.ellipse([4, 0, 11, 6], fill=straw, outline=INK)
    d.rectangle([4, 7, 11, 16], fill=straw, outline=INK)
    for x in (6, 9):
        d.line([(x, 13), (x, 15)], fill=straw_dark)
    d.ellipse([5, 8, 10, 13], fill=(178, 48, 40, 255))
    d.ellipse([7, 10, 8, 11], fill=(240, 232, 200, 255))
    for x, y in ((6, 3), (9, 3)):
        image.putpixel((x, y), INK)
    return image


def ability_icon(draw):
    """An 11x11 symbol for the cooldown icons, saved at three times the size."""
    image = Image.new("RGBA", (11, 11))
    draw(ImageDraw.Draw(image))
    return image.resize((33, 33), Image.NEAREST)


def icon_whip():
    def draw(d):
        d.line([(1, 9), (3, 7)], fill=(122, 82, 44, 255), width=2)
        d.line([(4, 6), (8, 2), (10, 3), (10, 6), (8, 8), (6, 7)], fill=(232, 190, 110, 255))
    return ability_icon(draw)


def icon_roll():
    def draw(d):
        white = (240, 232, 200, 255)
        d.arc([2, 1, 10, 9], 200, 100, fill=white)
        d.polygon([(2, 2), (2, 6), (5, 5)], fill=white)
        for y in (8, 10):
            d.line([(0, y), (4, y)], fill=white)
    return ability_icon(draw)


def icon_ember():
    def draw(d):
        d.polygon([(5, 0), (8, 4), (9, 7), (7, 10), (3, 10), (1, 7), (2, 4), (4, 5)],
                  fill=(232, 98, 40, 255), outline=INK)
        d.polygon([(5, 5), (7, 8), (5, 9), (3, 8)], fill=(255, 214, 90, 255))
    return ability_icon(draw)


def icon_gale():
    def draw(d):
        air = (190, 250, 240, 255)
        d.line([(0, 3), (7, 3), (8, 2), (7, 1), (6, 1)], fill=air)
        d.line([(0, 5), (9, 5), (10, 6), (9, 7), (8, 7)], fill=air)
        d.line([(0, 8), (5, 8), (6, 9), (5, 10), (4, 10)], fill=air)
    return ability_icon(draw)


def icon_spirit():
    def draw(d):
        d.polygon([(3, 1), (7, 1), (9, 4), (9, 10), (7, 8), (5, 10), (3, 8), (1, 10), (1, 4)],
                  fill=(200, 236, 255, 255), outline=INK)
        for x in (4, 6):
            d.line([(x, 4), (x, 5)], fill=INK)
    return ability_icon(draw)


def icon_weak():
    def draw(d):
        red, white = (232, 72, 56, 255), (240, 232, 200, 255)
        d.ellipse([1, 1, 9, 9], outline=red)
        d.ellipse([3, 3, 7, 7], outline=white)
        d.point([(5, 5)], fill=red)
        for line in ([(5, 0), (5, 2)], [(5, 8), (5, 10)], [(0, 5), (2, 5)], [(8, 5), (10, 5)]):
            d.line(line, fill=red)
    return ability_icon(draw)


def icon_stun():
    def draw(d):
        gold, white = (255, 214, 90, 255), (255, 252, 224, 255)
        for x, y in ((3, 2), (8, 5), (3, 8)):
            d.line([(x - 2, y), (x + 2, y)], fill=gold)
            d.line([(x, y - 2), (x, y + 2)], fill=gold)
            d.point([(x, y)], fill=white)
    return ability_icon(draw)


def icon_combo():
    """Three blows, each higher than the last."""
    def draw(d):
        for x, top, color in ((1, 7, (232, 150, 60, 255)), (4, 4, (255, 196, 70, 255)),
                              (7, 1, (255, 232, 140, 255))):
            d.rectangle([x, top, x + 2, 10], fill=color, outline=INK)
    return ability_icon(draw)


def icon_fury():
    def draw(d):
        for top, color in ((1, (255, 120, 70, 255)), (5, (220, 56, 44, 255))):
            d.polygon([(5, top), (10, top + 4), (8, top + 5), (5, top + 3), (2, top + 5),
                       (0, top + 4)], fill=color, outline=INK)
    return ability_icon(draw)


def icon_resist():
    """A whole shield."""
    def draw(d):
        d.polygon([(1, 1), (9, 1), (9, 6), (5, 10), (1, 6)], fill=(150, 170, 190, 255), outline=INK)
        d.polygon([(3, 3), (7, 3), (7, 6), (5, 8), (3, 6)], fill=(214, 224, 234, 255))
    return ability_icon(draw)


def icon_safe():
    """A golden shield with a spark."""
    def draw(d):
        d.polygon([(1, 1), (9, 1), (9, 6), (5, 10), (1, 6)], fill=(232, 180, 60, 255), outline=INK)
        d.line([(5, 2), (5, 7)], fill=(255, 250, 220, 255))
        d.line([(3, 4), (7, 4)], fill=(255, 250, 220, 255))
    return ability_icon(draw)


def icon_trail():
    """Flames along the ground."""
    def draw(d):
        for x, top in ((0, 4), (4, 1), (7, 5)):
            d.polygon([(x + 2, top), (x + 3, 8), (x, 8)], fill=(232, 98, 40, 255))
            d.line([(x + 1, 7), (x + 2, 7)], fill=(255, 214, 90, 255))
        d.line([(0, 9), (10, 9)], fill=(255, 214, 90, 255))
    return ability_icon(draw)


def icon_taunt():
    """An eye, turned towards the spirit."""
    def draw(d):
        d.polygon([(0, 5), (3, 2), (7, 2), (10, 5), (7, 8), (3, 8)],
                  fill=(240, 232, 200, 255), outline=INK)
        d.rectangle([4, 4, 6, 6], fill=(70, 170, 220, 255))
        d.point([(5, 5)], fill=INK)
    return ability_icon(draw)


def icon_stand():
    """A heart held together."""
    def draw(d):
        d.polygon([(1, 2), (3, 1), (5, 3), (7, 1), (9, 2), (9, 5), (5, 10), (1, 5)],
                  fill=(224, 62, 66, 255), outline=INK)
        d.line([(5, 3), (4, 5), (6, 6), (5, 9)], fill=(255, 224, 220, 255))
    return ability_icon(draw)


def icon_possessed():
    def draw(d):
        d.ellipse([1, 1, 9, 9], fill=(150, 220, 110, 255), outline=INK)
        for x in (3, 6):
            d.rectangle([x, 4, x + 1, 5], fill=INK)
        d.line([(3, 7), (4, 8), (5, 7), (6, 8), (7, 7)], fill=INK)
    return ability_icon(draw)


def icon_shield():
    """A slab of carved stone."""
    def draw(d):
        d.polygon([(1, 1), (9, 1), (9, 6), (5, 10), (1, 6)], fill=(150, 150, 156, 255), outline=INK)
        d.line([(5, 3), (5, 8)], fill=(210, 210, 216, 255))
        d.line([(3, 4), (7, 4)], fill=(210, 210, 216, 255))
    return ability_icon(draw)


def icon_grudge():
    """A scowl."""
    def draw(d):
        d.ellipse([1, 1, 9, 9], fill=(232, 120, 60, 255), outline=INK)
        d.line([(3, 3), (4, 4)], fill=INK)
        d.line([(7, 3), (6, 4)], fill=INK)
        d.point([(3, 5), (7, 5)], fill=INK)
        d.line([(3, 8), (4, 7), (6, 7), (7, 8)], fill=INK)
    return ability_icon(draw)


def icon_patient():
    """An hourglass."""
    def draw(d):
        d.polygon([(2, 1), (8, 1), (5, 5)], fill=(240, 210, 120, 255), outline=INK)
        d.polygon([(5, 5), (8, 9), (2, 9)], fill=(240, 210, 120, 255), outline=INK)
    return ability_icon(draw)


def icon_tailwind():
    """Two chevrons rushing on."""
    def draw(d):
        for x in (1, 5):
            d.line([(x, 2), (x + 3, 5), (x, 8)], fill=(170, 236, 200, 255), width=2)
    return ability_icon(draw)


def sweep():
    """A bough swinging through the half circle to the right of its trunk: five
    frames, the last of them fading."""
    frames = []
    size = (65, 129)
    box = [-64, 0, 64, 128]
    for i in range(5):
        image = Image.new("RGBA", size)
        d = ImageDraw.Draw(image)
        reach = min(i + 1, 4) * 45
        fade = 0.45 if i == 4 else 1.0
        d.pieslice(box, -90, -90 + reach, fill=(150, 112, 70, int(90 * fade)))
        # Scratches along the path it took, and the rim it reached.
        for inset, color in ((0, (214, 190, 140)), (14, (150, 112, 70)), (30, (120, 90, 58))):
            d.arc([box[0] + inset, box[1] + inset, box[2] - inset, box[3] - inset],
                  -90, -90 + reach, fill=color + (int(255 * fade),), width=2)
        if i < 4:
            end = math.radians(-90 + reach)
            tip = (64 * math.cos(end), 64 + 64 * math.sin(end))
            d.line([(0, 64), tip], fill=(92, 62, 36, 255), width=4)
            rng = random.Random(i)
            for _ in range(14):
                along = rng.uniform(0.4, 1.0)
                x, y = tip[0] * along, 64 + (tip[1] - 64) * along
                x, y = x + rng.randint(-5, 5), y + rng.randint(-5, 5)
                d.rectangle([x, y, x + 2, y + 1], fill=rng.choice(((74, 128, 52, 255), (32, 82, 36, 255))))
        frames.append(image)
    return strip(frames)


def goo():
    """Three frames of slime sucking at someone's boots."""
    frames = []
    for i in range(3):
        image = Image.new("RGBA", (18, 16))
        d = ImageDraw.Draw(image)
        d.ellipse([1, 10, 16, 15], fill=(96, 200, 84, 190), outline=(30, 84, 36, 255))
        # Bubbles rising, each at its own height.
        for x, phase in ((3, 0), (13, 1), (8, 2)):
            y = 9 - ((i + phase) % 3) * 3
            d.ellipse([x - 1, y - 1, x + 1, y + 1], fill=(188, 246, 160, 255))
        # A drip running off.
        d.line([(5, 5 + i * 2), (5, 7 + i * 2)], fill=(96, 200, 84, 255))
        frames.append(image)
    return strip(frames)


def bow():
    """A bent bow facing right, its string drawn back behind it."""
    image = Image.new("RGBA", (9, 17))
    d = ImageDraw.Draw(image)
    d.line([(2, 0), (5, 3), (7, 6), (7, 10), (5, 13), (2, 16)], fill=(150, 98, 44, 255), width=2)
    d.line([(2, 1), (0, 8), (2, 15)], fill=(232, 228, 210, 255))
    d.line([(6, 7), (6, 9)], fill=(90, 54, 24, 255), width=2)
    return image


def arrow():
    """Flying to the right."""
    image = Image.new("RGBA", (15, 5))
    d = ImageDraw.Draw(image)
    d.line([(2, 2), (11, 2)], fill=(168, 120, 72, 255))
    d.polygon([(10, 0), (14, 2), (10, 4)], fill=(206, 214, 222, 255))
    d.line([(0, 0), (3, 2), (0, 4)], fill=(150, 232, 214, 255))
    return image


def icon_slow():
    """A boot stuck in a puddle of ooze."""
    def draw(d):
        d.rectangle([3, 1, 5, 6], fill=(168, 120, 72, 255))
        d.rectangle([3, 5, 8, 7], fill=(168, 120, 72, 255))
        d.ellipse([0, 7, 10, 10], fill=(96, 200, 84, 255))
    return ability_icon(draw)


def cave_floor(seed):
    """Wet rock, walled in by darker stone and a few glowing mushrooms."""
    rng = random.Random(seed)
    image = Image.new("RGBA", (320, 180), (44, 40, 52, 255))
    d = ImageDraw.Draw(image)
    for _ in range(2200):
        x, y = rng.randrange(320), rng.randrange(180)
        d.point((x, y), fill=rng.choice(((56, 52, 66, 255), (34, 31, 42, 255), (62, 58, 70, 255))))
    for _ in range(28):
        x, y = rng.randrange(30, 290), rng.randrange(35, 160)
        d.line([(x, y), (x + rng.randint(-9, 9), y + rng.randint(2, 7)),
                (x + rng.randint(-12, 12), y + rng.randint(6, 12))], fill=(30, 27, 37, 255))
    rim = [(x, y) for x in range(0, 321, 9) for y in (0, 7, 180)]
    rim += [(x, y) for y in range(10, 180, 9) for x in (0, 320)]
    for x, y in rim:
        r = rng.randint(6, 11)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(24, 20, 30, 255), outline=(62, 54, 72, 255))
    # Stalactites along the top.
    for x in range(6, 320, 17):
        length = rng.randint(6, 16)
        d.polygon([(x - 4, 8), (x + 4, 8), (x, 8 + length)], fill=(30, 25, 38, 255))
    for cx, cy in ((22, 36), (298, 40), (28, 152), (292, 150)):
        for dx, dy, r in ((0, 0, 4), (7, 3, 3), (-5, 4, 2)):
            x, y = cx + dx, cy + dy
            d.line([(x, y), (x, y + r + 1)], fill=(190, 200, 190, 255))
            d.pieslice([x - r, y - r, x + r, y + r], 180, 360, fill=(80, 220, 170, 255))
    return image


def cave():
    return cave_floor(31)


def cave_camp():
    """A ledge outside the slime's lair: a tent, and the mouth it oozes from."""
    image = cave_floor(52)
    d = ImageDraw.Draw(image)
    # The back wall of the cave. Its foot is where the camp stops being walkable.
    rng = random.Random(77)
    foot = [(x, rng.randint(73, 78)) for x in range(0, 321, 10)]
    d.polygon([(0, 0), (320, 0)] + foot[::-1], fill=(27, 22, 35, 255))
    for x in range(4, 320, 13):
        top = rng.randint(14, 44)
        d.polygon([(x, top), (x + 7, top + 6), (x + 5, 70), (x - 3, 68)],
                  fill=rng.choice(((34, 28, 43, 255), (40, 33, 50, 255))))
    for x in range(6, 320, 17):
        d.polygon([(x - 4, 0), (x + 4, 0), (x, rng.randint(9, 22))], fill=(17, 14, 23, 255))
    # A pale lip and the shade under it, so that the edge reads at a glance.
    d.line(foot, fill=(104, 92, 120, 255), width=2)
    d.line([(x, y + 3) for x, y in foot], fill=(20, 17, 27, 255), width=2)
    # A lopsided outcrop of broken rock, split by a jagged mouth.
    lit, edge = (92, 80, 106, 255), (16, 13, 22, 255)
    d.polygon([(206, 83), (210, 62), (218, 58), (215, 45), (227, 38), (232, 24), (241, 29),
               (249, 17), (256, 31), (267, 27), (270, 42), (283, 44), (280, 58), (292, 66),
               (288, 83)], fill=(58, 50, 70, 255), outline=edge)
    for facet, shade in (([(210, 62), (218, 58), (226, 66), (221, 83), (206, 83)], (44, 37, 55, 255)),
                         ([(227, 38), (232, 24), (241, 29), (237, 45), (222, 50)], lit),
                         ([(249, 17), (256, 31), (252, 40), (241, 29)], lit),
                         ([(270, 42), (283, 44), (280, 58), (268, 55)], lit),
                         ([(280, 58), (292, 66), (288, 83), (274, 83), (272, 68)], (40, 33, 50, 255))):
        d.polygon(facet, fill=shade, outline=edge)
    d.polygon([(232, 82), (235, 68), (232, 60), (240, 53), (242, 44), (248, 49), (253, 40),
               (257, 52), (265, 55), (263, 65), (270, 71), (267, 82)], fill=(6, 8, 8, 255),
              outline=edge)
    # Fangs of stone hanging into the dark.
    for x, y, length in ((240, 53, 9), (249, 49, 6), (259, 54, 11)):
        d.polygon([(x - 2, y), (x + 3, y), (x, y + length)], fill=(72, 62, 86, 255))
    # Fallen stones at the foot.
    for x, y, r in ((226, 83, 5), (274, 85, 4), (282, 86, 2)):
        d.polygon([(x - r, y + 2), (x - r + 1, y - 2), (x + 1, y - r), (x + r, y - 1),
                   (x + r - 1, y + 2)], fill=lit, outline=edge)
    for x, y, r in ((236, 80, 6), (250, 83, 9), (265, 80, 5), (246, 92, 3), (261, 94, 2)):
        d.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill=(90, 190, 80, 255))
        d.point((x - r // 2, y - 1), fill=(200, 250, 180, 255))
    d.polygon([(28, 92), (52, 58), (76, 92)], fill=(176, 148, 96, 255), outline=INK)
    d.polygon([(44, 92), (52, 68), (60, 92)], fill=(48, 34, 20, 255), outline=INK)
    d.rectangle([80, 84, 92, 94], fill=(128, 90, 48, 255), outline=INK)
    return image


def slime():
    """Two frames, eyes open and blinking."""
    frames = []
    for blink in (False, True):
        image = Image.new("RGBA", (46, 38))
        d = ImageDraw.Draw(image)
        d.pieslice([1, 1, 44, 62], 180, 360, fill=(96, 200, 84, 235), outline=(30, 84, 36, 255))
        d.ellipse([1, 24, 44, 37], fill=(96, 200, 84, 235), outline=(30, 84, 36, 255))
        d.rectangle([2, 23, 43, 31], fill=(96, 200, 84, 235))
        d.ellipse([10, 8, 18, 14], fill=(188, 246, 160, 255))
        for x in (13, 28):
            if blink:
                d.line([(x, 22), (x + 4, 22)], fill=INK)
            else:
                d.ellipse([x, 18, x + 5, 25], fill=INK)
                d.point((x + 1, 19), fill=(255, 255, 255, 255))
        d.arc([18, 24, 28, 30], 0, 180, fill=INK)
        frames.append(image)
    return strip(frames)


def burst():
    """Ember's burst: a ball of fire that opens into a ring."""
    frames = []
    for i, radius in enumerate((8, 12, 15, 17)):
        image = Image.new("RGBA", (44, 44))
        d = ImageDraw.Draw(image)
        rng = random.Random(40 + i)
        for n in range(14):
            angle = math.tau * n / 14 + rng.random() * 0.3
            tip = radius + rng.randint(-2, 2)
            x, y = 22 + math.cos(angle) * tip, 22 + math.sin(angle) * tip
            size = 4 - i // 2
            d.ellipse([x - size, y - size, x + size, y + size], fill=(232, 90, 34, 255))
            d.ellipse([x - size + 2, y - size + 2, x + size - 1, y + size - 1],
                      fill=(255, 190, 60, 255))
        if i < 2:
            inner = radius - 3
            d.ellipse([22 - inner, 22 - inner, 22 + inner, 22 + inner], fill=(255, 190, 60, 255))
            d.ellipse([26 - inner, 26 - inner, 18 + inner, 18 + inner], fill=(255, 246, 200, 255))
        frames.append(image)
    return strip(frames)


def gust():
    """Gale's gust: curls of wind racing outwards."""
    frames = []
    for i, radius in enumerate((10, 18, 25, 30)):
        image = Image.new("RGBA", (64, 64))
        d = ImageDraw.Draw(image)
        alpha = 255 - i * 45
        for arm in range(4):
            start = arm * 90 + i * 35
            box = [32 - radius, 32 - radius, 32 + radius, 32 + radius]
            d.arc(box, start, start + 70, fill=(220, 255, 250, alpha), width=2)
            inner = [box[0] + 5, box[1] + 5, box[2] - 5, box[3] - 5]
            d.arc(inner, start + 25, start + 75, fill=(130, 220, 210, alpha), width=1)
        frames.append(image)
    return strip(frames)


def summon():
    """The spirit's arrival: a circle on the ground and light rising from it."""
    frames = []
    pale, blue = (220, 250, 255, 255), (110, 200, 240, 255)
    for i in range(4):
        image = Image.new("RGBA", (32, 40))
        d = ImageDraw.Draw(image)
        reach = 8 + i * 2
        d.ellipse([16 - reach, 34 - reach // 3, 16 + reach, 34 + reach // 3], outline=blue)
        for n, x in enumerate((7, 12, 16, 21, 25)):
            top = 30 - i * 8 - (n % 2) * 5
            d.line([(x, top), (x, top + 9 - i)], fill=pale if n % 2 else blue)
        frames.append(image)
    return strip(frames)


def vignette():
    """Clear in the middle and solid at the rim, dithered into a few steps. White,
    so that the game can tint it."""
    bayer = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
    image = Image.new("RGBA", (240, 135))
    for y in range(image.height):
        for x in range(image.width):
            reach = math.hypot((x - 119.5) / 120.0, (y - 67) / 67.5)
            strength = min(max((reach - 0.35) / 0.85, 0.0), 1.0)
            step = int(strength * 8 + (bayer[y % 4][x % 4] + 0.5) / 16)
            image.putpixel((x, y), (255, 255, 255, min(step, 8) * 255 // 8))
    return image


# --- The third floor: a drowned moon temple and its three-headed serpent. ---

SEA = dict(sky=[(5, 9, 24), (9, 18, 40), (14, 34, 58)], moon=(226, 244, 232), halo=(40, 90, 110),
    water=(10, 44, 62), deep=(6, 26, 44), glint=(52, 128, 140), foam=(178, 244, 232),
    stone=(112, 126, 128), light=(156, 172, 166), dark=(70, 82, 92), seam=(56, 68, 78),
    moss=(62, 108, 80), glow=(96, 240, 222), gold=(176, 142, 70))
SCALES = {
    "teal": dict(scale=(32, 126, 112), shade=(16, 74, 78), belly=(206, 214, 164), fin=(52, 190, 170), eye=(255, 214, 80)),
    "crimson": dict(scale=(176, 48, 62), shade=(108, 22, 46), belly=(238, 184, 150), fin=(240, 108, 76), eye=(255, 236, 120)),
    "gold": dict(scale=(206, 156, 44), shade=(136, 92, 28), belly=(250, 232, 170), fin=(246, 204, 84), eye=(120, 250, 232)),
}
SEA_INK = (4, 14, 20, 255)
BAYER4 = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))


def blend(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b)) + (255,)


def pool(image, x, y, rx, ry, color, strength):
    """A dithered pool of light."""
    px = image.load()
    for j in range(max(0, y - ry), min(image.height, y + ry)):
        for i in range(max(0, x - rx), min(image.width, x + rx)):
            d = math.hypot((i - x) / rx, (j - y) / ry)
            if d >= 1:
                continue
            step = int((1 - d) * 4 + (BAYER4[j % 4][i % 4] + 0.5) / 16)
            if step:
                px[i, j] = blend(px[i, j][:3], color, min(step * strength / 4, 1))


def night_sea(seed):
    p, rng = SEA, random.Random(seed)
    image = Image.new("RGBA", (320, 180), p["water"])
    d = ImageDraw.Draw(image)
    for y in range(52):
        band = y / 52 * 2
        i = min(int(band), 1)
        for x in range(320):
            d.point((x, y), p["sky"][i + (int((band - i) * 16) > BAYER4[y % 4][x % 4])])
    for _ in range(70):
        d.point((rng.randrange(320), rng.randrange(36)), blend(p["sky"][0], p["moon"], rng.random()))
    pool(image, 232, 18, 34, 26, p["halo"], 0.9)
    d.ellipse([222, 8, 242, 28], fill=p["moon"])
    for cx, cy, r in ((228, 14, 3), (236, 21, 2), (231, 23, 1)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=blend(p["moon"], p["halo"], 0.3))
    far = blend(p["sky"][2], p["deep"], 0.6)
    for x, w, h in ((6, 16, 30), (30, 8, 18), (74, 22, 14), (108, 10, 24), (190, 14, 16),
                    (262, 9, 27), (284, 24, 20), (310, 10, 33)):
        d.rectangle([x, 52 - h, x + w, 52], fill=far)
        for k in range(x, x + w, 4):
            d.rectangle([k, 52 - h - rng.randrange(1, 5), k + 2, 52 - h], fill=far)
        d.point((x + w // 2, 52 - h + 6), p["glow"])
    for y in range(52, 180):
        t = (y - 52) / 128
        for x in range(320):
            d.point((x, y), p["water"] if BAYER4[y % 4][x % 4] > t * 15 else p["deep"])
    for _ in range(260):
        x, y = rng.randrange(320), rng.randrange(54, 180)
        d.line([(x, y), (x + rng.randrange(2, 9), y)], fill=blend(p["water"], p["glint"], rng.random()))
    for y in range(54, 180, 3):
        w = 3 + rng.randrange(14) * (180 - y) // 180
        d.line([(232 - w, y), (232 + w - rng.randrange(8), y)], fill=blend(p["water"], p["moon"], 0.35))
    return image


def drowned_column(image, x, base, h, seed):
    p, rng = SEA, random.Random(seed)
    d = ImageDraw.Draw(image)
    d.rectangle([x - 6, base - h, x + 6, base], fill=p["stone"], outline=p["seam"])
    d.rectangle([x + 2, base - h + 1, x + 5, base - 1], fill=p["dark"])
    d.line([(x - 4, base - h + 1), (x - 4, base - 1)], fill=p["light"])
    d.polygon([(x - 7, base - h), (x - 7, base - h - 3), (x - 2, base - h - 6),
               (x + 2, base - h - 2), (x + 7, base - h - 4), (x + 7, base - h)],
              fill=p["stone"], outline=p["seam"])
    for y in range(base - h + 8, base - 4, 11):
        d.line([(x - 6, y), (x + 6, y)], fill=p["seam"])
    for _ in range(26):
        d.point((x + rng.randrange(-6, 4), base - rng.randrange(0, 14)), p["moss"])
    d.rectangle([x - 1, base - h // 2 - 2, x + 1, base - h // 2 + 2], fill=p["glow"])
    pool(image, x, base - h // 2, 14, 16, p["glow"], 0.3)
    d.line([(x - 10, base + 1), (x + 10, base + 1)], fill=p["foam"])


def motes(image, seed, count):
    rng = random.Random(seed)
    for _ in range(count):
        x, y = rng.randrange(4, 316), rng.randrange(30, 176)
        pool(image, x, y, 3, 3, SEA["glow"], 0.5)
        image.putpixel((x, y), SEA["glow"] + (255,))


def drowned_arena():
    """The round floor. The game draws the tide over it."""
    p, rng = SEA, random.Random(5)
    image = night_sea(3)
    for x, base, h, s in ((24, 92, 40, 1), (296, 94, 36, 2), (160, 66, 18, 3)):
        drowned_column(image, x, base, h, s)
    cx, cy, rx, ry = 160, 122, 132, 50
    d = ImageDraw.Draw(image)
    d.ellipse([cx - rx, cy - ry + 6, cx + rx, cy + ry + 6], fill=p["seam"])
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=p["stone"])
    art = Image.new("RGBA", image.size)
    a = ImageDraw.Draw(art)
    for _ in range(420):
        x, y = rng.randrange(320), rng.randrange(180)
        a.rectangle([x, y, x + rng.randrange(1, 7), y + 1], fill=rng.choice([p["light"], p["dark"]]))
    for f in (0.82, 0.55, 0.28):
        a.ellipse([cx - rx * f, cy - ry * f, cx + rx * f, cy + ry * f], outline=p["seam"])
    for k in range(16):
        t = math.tau * k / 16
        a.line([(cx + math.cos(t) * rx * 0.55, cy + math.sin(t) * ry * 0.55),
                (cx + math.cos(t) * rx, cy + math.sin(t) * ry)], fill=p["seam"])
    for k in range(230):
        t = k / 230 * math.tau * 2.2
        r = 0.06 + k / 230 * 0.46
        x, y = cx + math.cos(t) * rx * r, cy + math.sin(t) * ry * r
        a.rectangle([x - 1, y - 1, x + 1, y], fill=p["gold"] if k % 9 < 6 else p["glow"])
    for _ in range(46):
        t = rng.random() * math.tau
        r = 0.7 + rng.random() * 0.3
        x, y = int(cx + math.cos(t) * rx * r), int(cy + math.sin(t) * ry * r)
        for _ in range(9):
            a.point((x + rng.randrange(-4, 5), y + rng.randrange(-2, 3)), p["moss"])
    mask = Image.new("L", image.size)
    ImageDraw.Draw(mask).ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=255)
    image.alpha_composite(Image.composite(art, Image.new("RGBA", image.size),
                                          ImageChops.multiply(mask, art.getchannel("A"))))
    motes(image, 9, 24)
    return image


def drowned_camp():
    """A dock over the sea: the old man at its left end, the temple door on the right.
    Painted the other way round and then mirrored."""
    p = SEA
    image = night_sea(11)
    for x, base, h, s in ((40, 96, 46, 1), (96, 74, 20, 2), (288, 110, 58, 3)):
        drowned_column(image, x, base, h, s)
    d = ImageDraw.Draw(image)
    d.rectangle([0, 112, 70, 150], fill=p["stone"], outline=p["seam"])
    d.rectangle([0, 150, 70, 156], fill=p["dark"], outline=p["seam"])
    for x in range(12, 70, 18):
        d.line([(x, 113), (x, 149)], fill=p["seam"])
    d.line([(0, 131), (70, 131)], fill=p["seam"])
    d.line([(0, 157), (72, 157)], fill=p["foam"])
    for x in range(92, 270, 34):
        d.rectangle([x, 140, x + 6, 160], fill=(58, 38, 30), outline=(26, 16, 18))
        d.line([(x - 4, 161), (x + 10, 161)], fill=p["foam"])
    d.rectangle([70, 140, 268, 145], fill=(70, 46, 34), outline=(26, 16, 18))
    d.rectangle([70, 120, 268, 140], fill=(128, 90, 60), outline=(30, 18, 20))
    rng = random.Random(4)
    for x in range(78, 268, 9):
        d.line([(x, 121), (x, 139)], fill=(78, 52, 38))
        d.point((x - 4, 123 + rng.randrange(3)), (52, 34, 28))
        d.point((x - 4, 136 + rng.randrange(3)), (52, 34, 28))
    d.line([(71, 121), (267, 121)], fill=(166, 122, 82))
    d.rectangle([8, 64, 56, 116], fill=p["dark"], outline=p["seam"])
    d.pieslice([8, 44, 56, 84], 180, 360, fill=p["dark"], outline=p["seam"])
    d.rectangle([17, 74, 47, 116], fill=(4, 12, 24))
    d.pieslice([17, 60, 47, 88], 180, 360, fill=(4, 12, 24))
    d.ellipse([28, 49, 36, 57], fill=p["glow"], outline=p["gold"])
    pool(image, 32, 98, 18, 22, p["glow"], 0.35)
    d = ImageDraw.Draw(image)
    # The old man's line and lantern.
    d.line([(244, 124), (288, 96)], fill=(160, 120, 80))
    d.line([(288, 96), (291, 156)], fill=(180, 200, 200))
    d.ellipse([285, 154, 297, 158], outline=p["foam"])
    d.line([(258, 134), (258, 104), (263, 102)], fill=(62, 40, 34), width=2)
    pool(image, 263, 108, 26, 24, (255, 170, 80), 0.55)
    d = ImageDraw.Draw(image)
    d.ellipse([260, 104, 267, 113], fill=(255, 190, 96), outline=(150, 70, 40))
    for y in range(160, 178, 3):
        d.line([(260, y), (266, y)], fill=blend(p["water"], (255, 170, 80), 0.6))
    motes(image, 21, 30)
    return image.transpose(Image.FLIP_LEFT_RIGHT)


def side_head(p, gape):
    """Seen from the side, facing right: long snout, horns, frill and whiskers."""
    s = Image.new("RGBA", (56, 44))
    d = ImageDraw.Draw(s)
    d.polygon([(16, 14), (2, 4), (8, 16), (0, 20), (10, 22), (4, 32), (20, 26)], fill=p["fin"], outline=SEA_INK)
    for line in ([(20, 12), (8, 2), (4, 4)], [(26, 10), (18, 0)]):
        d.line(line, fill=SEA_INK, width=4)
        d.line(line, fill=p["belly"], width=2)
    d.polygon([(16, 26), (30, 28 + gape // 3), (48, 27 + gape), (44, 31 + gape), (28, 33 + gape // 2), (16, 33)], fill=p["shade"], outline=SEA_INK)
    if gape:
        d.polygon([(22, 26), (50, 24), (46, 27 + gape), (30, 28 + gape // 3)], fill=(84, 12, 40))
    d.polygon([(14, 14), (24, 9), (36, 10), (42, 15), (53, 18), (54, 23), (50, 26), (32, 26), (16, 29), (12, 22)], fill=p["scale"], outline=SEA_INK)
    d.line([(18, 27), (32, 24), (50, 24)], fill=p["belly"])
    for x in (34, 39, 44, 49):
        d.polygon([(x - 1, 26), (x + 1, 26), (x, 30)], fill=(240, 244, 224))
    if gape:
        for x in (36, 42):
            d.polygon([(x - 1, 27 + gape), (x + 1, 27 + gape), (x, 23 + gape)], fill=(240, 244, 224))
    d.polygon([(25, 14), (35, 13), (33, 19), (27, 19)], fill=p["eye"], outline=SEA_INK)
    d.line([(31, 14), (31, 18)], fill=(20, 8, 12))
    d.line([(23, 11), (37, 11)], fill=p["shade"], width=2)
    d.point((50, 19), SEA_INK)
    d.line([(46, 25), (52, 33), (50, 39), (54, 42)], fill=p["fin"])
    d.line([(40, 26), (42, 35), (36, 40)], fill=p["fin"])
    return s


def front_head(p):
    """Seen from in front and a little above: the snout comes towards the viewer."""
    s = Image.new("RGBA", (56, 52))
    d = ImageDraw.Draw(s)
    sides = (lambda x: x, lambda x: 55 - x)
    for m in sides:
        d.polygon([(m(x), y) for x, y in ((17, 14), (3, 9), (9, 18), (1, 22), (10, 26), (5, 34), (19, 28))], fill=p["fin"], outline=SEA_INK)
        horn = [(m(x), y) for x, y in ((20, 11), (13, 3), (6, 1))]
        d.line(horn, fill=SEA_INK, width=4)
        d.line(horn, fill=p["belly"], width=2)
    d.polygon([(18, 30), (37, 30), (36, 45), (31, 49), (24, 49), (19, 45)], fill=p["shade"], outline=SEA_INK)
    d.polygon([(21, 34), (34, 34), (32, 44), (23, 44)], fill=(84, 12, 40))
    d.polygon([(25, 40), (30, 40), (29, 45), (26, 45)], fill=(190, 70, 90))
    d.polygon([(21, 6), (34, 6), (42, 14), (41, 23), (36, 28), (35, 36), (31, 39),
               (24, 39), (20, 36), (19, 28), (14, 23), (13, 14)], fill=p["scale"], outline=SEA_INK)
    d.polygon([(24, 8), (31, 8), (31, 30), (29, 33), (26, 33), (24, 30)], fill=blend(p["scale"], p["belly"], 0.35))
    for k, y in enumerate((5, 10, 15)):
        d.polygon([(25, y + 3), (27.5, y - 4 + k), (30, y + 3)], fill=p["fin"], outline=SEA_INK)
    for m in sides:
        def at(*points):
            return [(m(x), y) for x, y in points]
        d.polygon(at((15, 17), (23, 20), (22, 25), (17, 23)), fill=p["eye"], outline=SEA_INK)
        d.line(at((20, 20), (20, 23)), fill=(20, 8, 12))
        d.line(at((13, 15), (24, 19)), fill=p["shade"], width=2)
        d.line(at((23, 35), (24, 36)), fill=SEA_INK, width=2)
        d.polygon(at((21, 38), (23, 38), (22, 43)), fill=(240, 244, 224))
        d.polygon(at((24, 46), (26, 46), (25, 43)), fill=(240, 244, 224))
        d.line(at((20, 34), (12, 38), (10, 45), (6, 47)), fill=p["fin"])
    return s


def serpent_head(color):
    """Frames: side with the mouth shut, side gaping, front."""
    frames = []
    for gape in (0, 9):
        frame = Image.new("RGBA", (56, 52))
        frame.alpha_composite(side_head(SCALES[color], gape), (0, 4))
        frames.append(frame)
    frames.append(front_head(SCALES[color]))
    return strip(frames)


def serpent_body(color):
    """Discs that make up a neck, in three sizes: outlines first, so that a row
    of them shows one rim, then the scaled fill."""
    p = SCALES[color]
    outlines, fills = [], []
    for r in (6, 8, 10):
        outline = Image.new("RGBA", (24, 24))
        ImageDraw.Draw(outline).ellipse([11 - r, 11 - r, 13 + r, 13 + r], fill=SEA_INK)
        outlines.append(outline)
        fill = Image.new("RGBA", (24, 24))
        d = ImageDraw.Draw(fill)
        d.ellipse([12 - r, 12 - r, 12 + r, 12 + r], fill=p["shade"])
        d.ellipse([11 - r * 0.8, 10 - r * 0.8, 11 + r * 0.8, 10 + r * 0.8], fill=p["scale"])
        d.line([(12 - r * 0.4, 12 + r * 0.62), (12 + r * 0.4, 12 + r * 0.62)], fill=p["belly"])
        fills.append(fill)
    return strip(outlines + fills)


# The volcano.
DEMON_INK = (20, 10, 14, 255)
DEMON_SKIN = (120, 32, 38, 255)
DEMON_DARK = (78, 18, 30, 255)
DEMON_LIT = (168, 56, 44, 255)
EMBER = (255, 150, 40, 255)
EMBER_HOT = (255, 220, 110, 255)
HORN = (216, 200, 170, 255)
IRON = (70, 66, 78, 255)
IRON_LIGHT = (110, 104, 118, 255)


def demon_frame(winged):
    """The Ember Tyrant: armoured, or with the armour torn off and wings out."""
    image = Image.new("RGBA", (72, 60))
    d = ImageDraw.Draw(image)

    def poly(points, fill):
        d.polygon(points, fill=fill, outline=DEMON_INK)

    if winged:
        for s in (-1, 1):
            c = 36
            poly([(c + s * 8, 24), (c + s * 20, 6), (c + s * 35, 4), (c + s * 31, 16), (c + s * 33, 28),
                  (c + s * 25, 24), (c + s * 24, 34), (c + s * 17, 29), (c + s * 9, 36)], DEMON_DARK)
            for tip in ((c + s * 35, 4), (c + s * 33, 28), (c + s * 24, 34)):
                d.line([(c + s * 20, 8), tip], fill=DEMON_LIT)
    for s in (-1, 1):
        poly([(36 + s * 3, 40), (36 + s * 11, 42), (36 + s * 12, 52), (36 + s * 14, 57),
              (36 + s * 5, 57), (36 + s * 6, 50)], DEMON_DARK)
    poly([(24, 22), (48, 22), (45, 34), (42, 43), (30, 43), (27, 34)], DEMON_SKIN)
    for s in (-1, 1):
        poly([(36 + s * 11, 22), (36 + s * 18, 27), (36 + s * 20, 38), (36 + s * 15, 44),
              (36 + s * 13, 36), (36 + s * 9, 29)], DEMON_SKIN)
        d.rectangle([36 + s * 17 - 3, 37, 36 + s * 17 + 2, 42], fill=DEMON_DARK, outline=DEMON_INK)
        if not winged:
            poly([(36 + s * 8, 19), (36 + s * 17, 20), (36 + s * 19, 28), (36 + s * 9, 27)], IRON)
            d.line([(36 + s * 10, 21), (36 + s * 16, 22)], fill=IRON_LIGHT)
            poly([(36 + s * 14, 20), (36 + s * 19, 13), (36 + s * 18, 22)], HORN)
    cracks = [[(36, 24), (34, 28), (37, 31), (35, 36)], [(34, 28), (29, 27)], [(37, 31), (42, 29)]]
    if winged:
        cracks += [[(30, 35), (33, 39), (31, 42)], [(42, 35), (39, 39)], [(22, 30), (20, 35)],
                   [(50, 30), (52, 36)]]
    else:
        poly([(28, 38), (44, 38), (46, 47), (36, 44), (26, 47)], IRON)
        d.rectangle([34, 39, 38, 42], fill=EMBER)
    for crack in cracks:
        d.line(crack, fill=EMBER)
    d.point((36, 28), fill=EMBER_HOT)
    d.point((35, 33), fill=EMBER_HOT)
    poly([(30, 11), (42, 11), (43, 19), (39, 24), (33, 24), (29, 19)], DEMON_SKIN)
    for s in (-1, 1):
        poly([(36 + s * 5, 12), (36 + s * 12, 10), (36 + s * 14, 2), (36 + s * 17, 11),
              (36 + s * 12, 16), (36 + s * 6, 15)], HORN)
        d.line([(36 + s * 2, 17), (36 + s * 4, 16)], fill=EMBER_HOT)
        d.point((36 + s * 3, 17), fill=EMBER)
    d.line([(33, 21), (39, 21)], fill=EMBER_HOT)
    for x in (34, 36, 38):
        d.point((x, 21), fill=DEMON_INK)
    # The cleaver.
    poly([(54, 40), (57, 39), (62, 12), (59, 11)], IRON)
    poly([(58, 4), (68, 2), (71, 14), (66, 24), (60, 20)], IRON_LIGHT)
    d.line([(68, 3), (70, 14), (66, 23)], fill=EMBER_HOT)
    d.line([(61, 7), (66, 8), (64, 18)], fill=EMBER)
    return image


def demon():
    return strip([demon_frame(False), demon_frame(True)])


def imp_frame(winged):
    image = Image.new("RGBA", (22, 20))
    d = ImageDraw.Draw(image)
    if winged:
        for s in (-1, 1):
            d.polygon([(11 + s * 3, 9), (11 + s * 10, 2), (11 + s * 9, 9), (11 + s * 7, 8),
                       (11 + s * 6, 12)], fill=DEMON_DARK, outline=DEMON_INK)
    d.line([(14, 15), (19, 16), (20, 12)], fill=DEMON_INK)
    d.point((20, 11), fill=EMBER)
    d.ellipse([7, 9, 15, 17], fill=DEMON_LIT, outline=DEMON_INK)
    d.ellipse([6, 3, 16, 12], fill=DEMON_LIT, outline=DEMON_INK)
    for s in (-1, 1):
        d.polygon([(11 + s * 3, 4), (11 + s * 6, 0), (11 + s * 5, 6)], fill=HORN, outline=DEMON_INK)
        d.point((11 + s * 2, 7), fill=EMBER_HOT)
        d.line([(11 + s * 2, 16), (11 + s * 3, 18)], fill=DEMON_INK)
    d.line([(9, 10), (13, 10)], fill=DEMON_INK)
    return image


def imp():
    return strip([imp_frame(False), imp_frame(True)])


def pillar():
    """Whole, then cracked."""
    frames = []
    for cracked in (False, True):
        image = Image.new("RGBA", (20, 40))
        d = ImageDraw.Draw(image)
        d.polygon([(2, 38), (4, 8), (9, 3), (16, 8), (18, 38)], fill=(96, 80, 86, 255), outline=DEMON_INK)
        d.polygon([(11, 38), (11, 5), (16, 8), (18, 38)], fill=(68, 54, 62, 255))
        d.line([(6, 13), (9, 20), (6, 28)], fill=(52, 40, 48, 255))
        d.line([(2, 38), (18, 38)], fill=(200, 90, 40, 255))
        if cracked:
            d.line([(4, 16), (10, 19), (8, 25), (14, 29), (12, 36)], fill=EMBER)
            d.line([(10, 19), (16, 15)], fill=EMBER)
        frames.append(image)
    return strip(frames)


def lava(seed):
    rng = random.Random(seed)
    image = Image.new("RGBA", (320, 180), (150, 44, 12, 255))
    d = ImageDraw.Draw(image)
    for _ in range(900):
        x, y, w = rng.randrange(320), rng.randrange(180), rng.randrange(2, 9)
        d.line([(x, y), (x + w, y)], fill=rng.choice(
            ((184, 78, 18, 255), (122, 30, 10, 255), (200, 108, 22, 255), (108, 22, 10, 255))))
    for _ in range(40):
        x, y = rng.randrange(320), rng.randrange(180)
        d.ellipse([x, y, x + 2, y + 2], fill=(236, 164, 56, 255))
    return image


def volcano_arena():
    """Only the lava: the floor is drawn by the game, as it falls away."""
    return lava(51)


def volcano_camp():
    """A ledge of black rock above the lava, and the gate into the crater."""
    rng = random.Random(61)
    image = lava(62)
    d = ImageDraw.Draw(image)
    ledge = [(4, 66), (90, 60), (226, 56), (318, 64), (316, 176), (200, 179), (80, 174), (3, 178)]
    d.polygon([(x, y + 4) for x, y in ledge], fill=(36, 20, 24, 255))
    d.polygon(ledge, fill=(58, 47, 54, 255), outline=(255, 170, 50, 255))
    for _ in range(700):
        x, y = rng.randrange(8, 312), rng.randrange(68, 174)
        d.line([(x, y), (x + rng.randrange(1, 4), y)],
               fill=rng.choice(((72, 60, 66, 255), (46, 36, 42, 255), (80, 66, 70, 255))))
    # The crater's wall, and the way through it.
    d.polygon([(196, 72), (206, 34), (228, 14), (250, 6), (274, 16), (296, 38), (306, 72)],
              fill=(46, 34, 40, 255), outline=DEMON_INK)
    d.polygon([(236, 74), (238, 46), (250, 34), (262, 46), (264, 74)], fill=(20, 8, 8, 255), outline=EMBER)
    d.ellipse([243, 56, 257, 72], fill=(150, 56, 16, 255))
    for x in (228, 270):
        d.polygon([(x, 56), (x - 5, 42), (x, 46), (x + 1, 36), (x + 5, 47), (x + 6, 56)], fill=EMBER)
        d.rectangle([x - 2, 56, x + 3, 72], fill=(30, 22, 26, 255), outline=DEMON_INK)
    # Spikes of rock round the ledge.
    for x, y, h in ((20, 76, 22), (44, 70, 14), (150, 66, 18), (180, 68, 10), (14, 170, 16), (306, 168, 20)):
        d.polygon([(x - 6, y), (x - 2, y - h), (x + 6, y)], fill=(76, 62, 70, 255), outline=DEMON_INK)
    return image


SPRITES = {
    "sweep": sweep, "goo": goo, "bow": bow, "arrow": arrow, "icon_slow": icon_slow, "cave": cave, "cave_camp": cave_camp, "slime": slime,
    "drowned_arena": drowned_arena, "drowned_camp": drowned_camp,
    "serpent_head_teal": lambda: serpent_head("teal"),
    "serpent_head_crimson": lambda: serpent_head("crimson"),
    "serpent_head_gold": lambda: serpent_head("gold"),
    "serpent_body_teal": lambda: serpent_body("teal"),
    "serpent_body_crimson": lambda: serpent_body("crimson"),
    "serpent_body_gold": lambda: serpent_body("gold"),
    "vignette": vignette,
    "icon_fury": icon_fury, "icon_resist": icon_resist, "icon_safe": icon_safe, "icon_trail": icon_trail,
    "icon_taunt": icon_taunt, "icon_stand": icon_stand,
    "icon_possessed": icon_possessed, "burst": burst,
    "icon_shield": icon_shield, "icon_grudge": icon_grudge,
    "icon_patient": icon_patient, "icon_tailwind": icon_tailwind, "gust": gust, "summon": summon,
    "icon_weak": icon_weak, "icon_stun": icon_stun, "icon_combo": icon_combo,
    "relic": relic, "core_icon": core_icon,
    "crit": crit,
    "fallen": fallen,
    "icon_whip": icon_whip, "icon_roll": icon_roll, "icon_ember": icon_ember,
    "icon_gale": icon_gale, "icon_spirit": icon_spirit,
    "dummy": dummy,
    "menu": menu_icon,
    "door": door,
    "hollow_tree": hollow_tree, "ghost": ghost, "lantern": lantern, "thorns": thorns, "core": core,
    "forest_arena": forest_arena, "forest_camp": forest_camp,
    "volcano_arena": volcano_arena, "volcano_camp": volcano_camp,
    "demon": demon, "imp": imp, "pillar": pillar,
    "fullscreen": fullscreen_icon,
    "camp": camp, "old_man": old_man, "campfire": campfire,
    "background": background, "explorer": explorer, "guardian": guardian, "fist": fist,
    "boulder": boulder, "dust": dust, "slam": slam, "debris": debris, "spark": spark,
    "torch": torch,
}

if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    for name, draw in SPRITES.items():
        draw().save(OUT / f"{name}.png")
