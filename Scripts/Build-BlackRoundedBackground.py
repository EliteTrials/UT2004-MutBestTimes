"""Build matching black background and tintable border UI textures."""

from pathlib import Path
import struct


SIZE = 128
RADIUS = 3
BORDER = 1
SAMPLES = 8
RESOURCES = Path(__file__).resolve().parents[1] / "ClientBTimes/Resources"


def coverage(x: int, y: int, inset: int = 0) -> int:
    inside = 0
    radius = RADIUS - inset
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px = x + (sx + 0.5) / SAMPLES
            py = y + (sy + 0.5) / SAMPLES
            if not (inset <= px < SIZE - inset and inset <= py < SIZE - inset):
                continue
            cx = min(max(px, inset + radius), SIZE - inset - radius)
            cy = min(max(py, inset + radius), SIZE - inset - radius)
            inside += (px - cx) ** 2 + (py - cy) ** 2 <= radius ** 2
    return round(255 * inside / (SAMPLES * SAMPLES))


def main() -> None:
    # Uncompressed 32-bit BGRA, top-left origin, eight alpha bits.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    background = bytearray()
    border = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            edge_x = min(x, SIZE - 1 - x)
            edge_y = min(y, SIZE - 1 - y)
            outer = coverage(x, y) if edge_x < RADIUS and edge_y < RADIUS else 255
            inner = coverage(x, y, BORDER) if edge_x < RADIUS and edge_y < RADIUS else (
                0 if min(edge_x, edge_y) < BORDER else 255
            )
            background.extend((0, 0, 0, outer))
            border.extend((255, 255, 255, max(0, outer - inner)))
    (RESOURCES / "BlackRoundedBackground.tga").write_bytes(header + background)
    (RESOURCES / "BlackRoundedBackgroundBorder.tga").write_bytes(header + border)


if __name__ == "__main__":
    main()
