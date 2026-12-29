#!/usr/bin/env python3
"""Draws every sprite of the game into assets/ (needs Pillow).

Sprites are drawn at one third of screen resolution and shown 3x larger.
Animations are horizontal strips of equally sized frames.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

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


SPRITES = {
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
