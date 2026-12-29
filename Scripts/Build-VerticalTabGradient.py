"""Generate the opacity mask used by vertical tabs."""
import struct
from pathlib import Path

WIDTH, HEIGHT = 512, 64
STOPS = (0.0, 0.14, 0.44, 0.74, 0.86)
target = Path(__file__).resolve().parents[1] / "ClientBTimes/Resources/VerticalTabGradient.tga"
row = bytearray()
for x in range(WIDTH):
    position = x * (len(STOPS) - 1) / (WIDTH - 1)
    index = min(int(position), len(STOPS) - 2)
    alpha = STOPS[index] + (STOPS[index + 1] - STOPS[index]) * (position - index)
    row.extend((255, 255, 255, round(255 * alpha)))
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, WIDTH, HEIGHT, 32, 0x28)
target.write_bytes(header + row * HEIGHT)
