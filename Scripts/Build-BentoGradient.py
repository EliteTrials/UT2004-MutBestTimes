"""Generate the featured bento card fills used by the game UI."""
import math
import struct
from pathlib import Path

WIDTH, HEIGHT = 256, 64
RADIUS = 3.0
SAMPLES = 8
NORMAL_START = (27, 36, 44)
NORMAL_END = (39, 52, 62)
HOVER_START = (34, 44, 53)
HOVER_END = (48, 62, 74)
resource_dir = Path(__file__).resolve().parents[1] / "ClientBTimes/Resources"
dx, dy = math.sin(math.radians(115)), -math.cos(math.radians(115))
span = (WIDTH - 1) * dx + (HEIGHT - 1) * dy


def rounded_rect_distance(x, y):
    half_width = WIDTH * 0.5
    half_height = HEIGHT * 0.5
    dx = abs(x - half_width) - (half_width - RADIUS)
    dy = abs(y - half_height) - (half_height - RADIUS)
    outside_x = max(dx, 0.0)
    outside_y = max(dy, 0.0)
    return math.sqrt(outside_x * outside_x + outside_y * outside_y) + min(max(dx, dy), 0.0) - RADIUS


def build_texture(start, end):
    pixels = bytearray()
    for y in range(HEIGHT):
        for x in range(WIDTH):
            alpha = 0
            red = green = blue = 0.0
            for sample_y in range(SAMPLES):
                for sample_x in range(SAMPLES):
                    px = x + (sample_x + 0.5) / SAMPLES
                    py = y + (sample_y + 0.5) / SAMPLES
                    distance = rounded_rect_distance(px, py)
                    if distance > 0.0:
                        continue

                    t = (px * dx + py * dy) / span
                    fill = tuple(round(a + (z - a) * t) for a, z in zip(start, end))
                    red += fill[0]
                    green += fill[1]
                    blue += fill[2]
                    alpha += 255

            sample_count = SAMPLES * SAMPLES
            coverage = alpha / (255.0 * sample_count)
            if alpha > 0:
                red = round(red * 255.0 / alpha)
                green = round(green * 255.0 / alpha)
                blue = round(blue * 255.0 / alpha)
            else:
                red = green = blue = 0
            pixels.extend((blue, green, red, round(coverage * 255.0)))
    return pixels


header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, WIDTH, HEIGHT, 32, 0x28)
for name, start, end in (
    ("BentoFeaturedGradient.tga", NORMAL_START, NORMAL_END),
    ("BentoFeaturedGradientHover.tga", HOVER_START, HOVER_END),
):
    (resource_dir / name).write_bytes(header + build_texture(start, end))
