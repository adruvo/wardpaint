"""Puts a frame sequence into one contact sheet, so motion can be judged at a glance.

Usage: python tools/contact_sheet.py FOLDER [COLUMNS] [WIDTH]
       python tools/contact_sheet.py --out SHEET.png FILE.png FILE.png ...
Writes FOLDER/../<folder name>_sheet.png for a folder. Needs: pip install pillow
"""

import os
import sys

from PIL import Image, ImageDraw


def sheet(paths, out, columns=6, width=320):
    pictures = [(os.path.basename(path), Image.open(path).convert("RGB")) for path in paths]
    if not pictures:
        raise SystemExit("no pictures")
    height = round(width * pictures[0][1].height / pictures[0][1].width)
    rows = (len(pictures) + columns - 1) // columns
    result = Image.new("RGB", (columns * width, rows * height))
    draw = ImageDraw.Draw(result)
    for index, (name, picture) in enumerate(pictures):
        place = (index % columns * width, index // columns * height)
        result.paste(picture.resize((width, height), Image.LANCZOS), place)
        draw.text((place[0] + 6, place[1] + 4), name, fill=(255, 255, 255))
    result.save(out)
    print(out)


def main():
    arguments = sys.argv[1:]
    if arguments and arguments[0] == "--out":
        sheet(arguments[2:], arguments[1])
        return
    folder = arguments[0].rstrip("/\\")
    columns = int(arguments[1]) if len(arguments) > 1 else 6
    width = int(arguments[2]) if len(arguments) > 2 else 320
    files = sorted(os.path.join(folder, name) for name in os.listdir(folder) if name.endswith(".png"))
    sheet(files, folder + "_sheet.png", columns, width)


if __name__ == "__main__":
    main()
