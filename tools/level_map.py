"""Draws a level layout from above, so routes, arenas and spawn points can be checked at a glance.

Usage: python tools/level_map.py content/levels/last_lantern.json [OUT.png] [PIXELS_PER_METRE]
Writes out/level/<id>_map.png by default. Needs: pip install pillow

Shown: snow (grey), streams (blue), forests (dark green boxes), houses (brown, door in white),
fences (tall black, low grey), gates (yellow), paths (pale), lanterns (orange, dead: dark),
pickups (small squares), trigger zones (outlines: cyan checkpoint, magenta secret, red start
of an encounter, green exit), spawn markers (red dots with the encounter colour), the bot
route (white line with numbered steps).
"""

import json
import math
import os
import sys

from PIL import Image, ImageDraw


def main():
    path = sys.argv[1]
    level = json.load(open(path, encoding="utf-8"))
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join("out", "level", level["id"] + "_map.png")
    scale = float(sys.argv[3]) if len(sys.argv) > 3 else 6.0
    terrain = level["terrain"]
    ox, oz = terrain["origin"]
    width, depth = terrain["size"]
    image = Image.new("RGB", (int(width * scale), int(depth * scale)), (70, 78, 92))
    draw = ImageDraw.Draw(image)

    def at(x, z):
        return ((x - ox) * scale, (z - oz) * scale)

    for forest in level.get("forests", []):
        a, b = forest["from"], forest["to"]
        draw.rectangle([at(a[0], a[1]), at(b[0], b[1])], fill=(34, 52, 42))
    for stream in terrain.get("streams", []):
        draw.line([at(p[0], p[1]) for p in stream["points"]], fill=(52, 90, 140), width=int(stream["width"] * scale))
    for line in terrain.get("paths", []):
        draw.line([at(p[0], p[1]) for p in line], fill=(110, 116, 128), width=int(2.4 * scale))
    for hill in terrain.get("hills", []):
        x, z = hill["at"]
        r = hill["radius"]
        draw.ellipse([at(x - r, z - r), at(x + r, z + r)], outline=(120, 130, 150))
    for house in level.get("houses", []):
        x, z = house["at"]
        w, d = house["size"]
        yaw = math.radians(house.get("yaw", 0))
        corners = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
        points = [at(x + cx * math.cos(yaw) + cz * math.sin(yaw), z - cx * math.sin(yaw) + cz * math.cos(yaw)) for cx, cz in corners]
        draw.polygon(points, fill=(96, 66, 46), outline=(20, 14, 10))
        door = house.get("door")
        if door:
            frame = {0: ((-w / 2, d / 2), (1, 0)), 1: ((w / 2, d / 2), (0, -1)), 2: ((w / 2, -d / 2), (-1, 0)), 3: ((-w / 2, -d / 2), (0, 1))}
            (sx, sz), (dx, dz) = frame[door["wall"]]
            length = w if door["wall"] % 2 == 0 else d
            u = length / 2 + door.get("offset", 0)
            cx, cz = sx + dx * u, sz + dz * u
            px = x + cx * math.cos(yaw) + cz * math.sin(yaw)
            pz = z - cx * math.sin(yaw) + cz * math.cos(yaw)
            draw.ellipse([at(px - 0.6, pz - 0.6), at(px + 0.6, pz + 0.6)], fill=(240, 240, 230))
        draw.text(at(x - w / 2 + 0.3, z - 0.6), house["id"], fill=(240, 230, 210))
    for fence in level.get("fences", []):
        tall = fence.get("height", 1.0) >= 1.3
        draw.line([at(p[0], p[1]) for p in fence["points"]], fill=(10, 10, 10) if tall else (160, 160, 160), width=3 if tall else 2)
    for gate in level.get("gates", []):
        x, z = gate["at"]
        half = gate.get("width", 2.4) / 2
        draw.line([at(x - half, z), at(x + half, z)], fill=(240, 200, 40), width=5)
    for board in level.get("boards", []):
        x, z = board["at"]
        draw.rectangle([at(x - 0.9, z - 0.9), at(x + 0.9, z + 0.9)], outline=(240, 200, 40), width=2)
    for prop in level.get("props", []):
        x, z = prop["at"]
        draw.rectangle([at(x - 0.4, z - 0.4), at(x + 0.4, z + 0.4)], fill=(150, 130, 100))
    for lantern in level.get("lanterns", []):
        x, z = lantern["at"]
        colour = (255, 170, 80) if lantern.get("lit", True) else (40, 40, 40)
        draw.ellipse([at(x - 0.8, z - 0.8), at(x + 0.8, z + 0.8)], fill=colour)
    for pickup in level.get("pickups", []):
        x, z = pickup["at"]
        draw.rectangle([at(x - 0.35, z - 0.35), at(x + 0.35, z + 0.35)], fill=(120, 220, 120))
    colours = {"checkpoint": (60, 220, 230), "secret": (230, 60, 220), "start": (230, 60, 60), "exit": (60, 230, 60)}
    for zone in level.get("zones", []):
        x, z = zone["at"]
        sx, _, sz = zone.get("size", [4, 3, 4])
        colour = next((c for key, c in colours.items() if key in zone), (200, 200, 200))
        draw.rectangle([at(x - sx / 2, z - sz / 2), at(x + sx / 2, z + sz / 2)], outline=colour, width=2)
    markers = level.get("markers", {})
    for name, point in markers.items():
        x, z = point
        draw.ellipse([at(x - 0.6, z - 0.6), at(x + 0.6, z + 0.6)], fill=(220, 40, 40))
    route = [step["to"] for step in level.get("bot_route", []) if "to" in step]
    if len(route) > 1:
        draw.line([at(p[0], p[1]) for p in route], fill=(250, 250, 250), width=1)
    for index, point in enumerate(route):
        draw.text(at(point[0] + 0.5, point[1]), str(index), fill=(255, 255, 255))
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    image.save(out)
    print(out)


main()
