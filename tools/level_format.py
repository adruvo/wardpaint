"""Keeps a level layout in its hand-editing format: one entry per line in every list, the
terrain and marker sections one field per line, tabs for indentation.

The layout files in content/levels/ are the source of truth of a level; they are edited by
hand (see content/levels/README.md). Run this after an edit to put the file back in shape,
or with --check (tools\\lint.cmd does) to fail when a file is not in shape.

Usage: python tools/level_format.py [--check] content/levels/last_lantern.json [...]
"""

import json
import sys

ONE_FIELD_PER_LINE = ("terrain", "markers")


def _entry(item):
    return json.dumps(item, ensure_ascii=False)


def _section(name, value, indent):
    """A dict section with one field per line; lists of entries one entry per line."""
    lines = ['%s"%s": {' % (indent, name)]
    keys = list(value)
    for index, key in enumerate(keys):
        comma = "," if index < len(keys) - 1 else ""
        field = value[key]
        if isinstance(field, list) and field and isinstance(field[0], (dict, list)):
            lines.append('%s\t"%s": [' % (indent, key))
            for at, item in enumerate(field):
                lines.append("%s\t\t%s%s" % (indent, _entry(item), "," if at < len(field) - 1 else ""))
            lines.append("%s\t]%s" % (indent, comma))
        else:
            lines.append('%s\t"%s": %s%s' % (indent, key, _entry(field), comma))
    lines.append(indent + "}")
    return lines


def dump(level):
    lines = ["{"]
    keys = list(level)
    for index, key in enumerate(keys):
        comma = "," if index < len(keys) - 1 else ""
        value = level[key]
        if isinstance(value, list) and value and isinstance(value[0], dict):
            lines.append('\t"%s": [' % key)
            for at, item in enumerate(value):
                lines.append("\t\t%s%s" % (_entry(item), "," if at < len(value) - 1 else ""))
            lines.append("\t]" + comma)
        elif isinstance(value, dict) and key in ONE_FIELD_PER_LINE:
            section = _section(key, value, "\t")
            section[-1] += comma
            lines.extend(section)
        else:
            lines.append('\t"%s": %s%s' % (key, _entry(value), comma))
    lines.append("}")
    return "\n".join(lines) + "\n"


def main(arguments):
    check = "--check" in arguments
    paths = [a for a in arguments if a != "--check"]
    if not paths:
        print(__doc__)
        return 2
    failed = False
    for path in paths:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
        try:
            shaped = dump(json.loads(text))
        except json.JSONDecodeError as error:
            print("%s: not valid JSON: %s" % (path, error))
            failed = True
            continue
        if shaped == text:
            continue
        if check:
            print("%s: not in layout format; run python tools/level_format.py %s" % (path, path))
            failed = True
        else:
            with open(path, "w", encoding="utf-8", newline="\n") as handle:
                handle.write(shaped)
            print("formatted " + path)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
