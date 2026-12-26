#!/usr/bin/env python3
"""Reads the tables of docs/GAME_PLAN.md section 4 and writes one data file per area here.

Run after every change to the plan: python3 scripts/world/layout/make_layout.py
Never edit the .json files by hand. tests/world_layout_test.gd compares them with the plan.
"""
import json
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
PLAN = HERE.parents[2] / "docs" / "GAME_PLAN.md"
# area name here -> heading number of its table, name in the light table, top and bottom of the area
AREAS = {
    "farm": ("4.3", "farm", 30.0, 0.0),
    "layer1": ("4.4", "layer 1", 0.0, -20.0),
    "layer2": ("4.5", "layer 2", -20.0, -41.0),
    "layer3": ("4.6", "layer 3", -41.0, -62.0),
    "root": ("4.7", "root chamber", -62.0, -83.0),
}


def section(text, number):
    return re.search(rf"^### {re.escape(number)} .*?(?=^##)", text, re.M | re.S).group(0)


def rows(text):
    """Cells of every table line, without the header."""
    out = [[c.strip() for c in line.strip().strip("|").split("|")] for line in text.splitlines() if line.startswith("|")]
    return out[2:]


def scale(cell):
    """Turns the scale column into numbers. 'copies' hang end to end, 'size' is metres to be scaled to."""
    if m := re.fullmatch(r"to ([\d.]+) m (wide|tall)", cell):
        return {"size": {m.group(2): float(m.group(1))}}
    if m := re.fullmatch(r"(\d+) x ([\d.]+)", cell):
        return {"copies": int(m.group(1)), "scale": [float(m.group(2))] * 3}
    parts = [float(p) for p in cell.split(",")]
    return {"scale": parts if len(parts) == 3 else parts * 3}


def item(cells):
    name, model, x, y, z, turn, size, note = cells
    return {"id": name, "model": model.strip("()"), "at": [float(x), float(y), float(z)], "turn": float(turn), **scale(size), "note": note}


def lights(text, area):
    for name, where, colours, walls, accents in rows(section(text, "4.8")):
        if name == area and area != "farm":
            return {
                "lights": [
                    {"at": [float(n) for n in m.group(1).split(",")], "range": float(m.group(2)), "energy": float(m.group(3))}
                    for m in re.finditer(r"\(([^)]*)\) ([\d.]+) m, ([\d.]+)", where)
                ],
                "colors": re.findall(r"#\w{6}", colours),
                "walls": walls,
                "accents": re.findall(r"#\w{6}", accents),
            }
    return {"lights": [], "colors": [], "walls": "", "accents": []}


def main():
    text = PLAN.read_text()
    for area, (number, light_name, top, bottom) in AREAS.items():
        items = [item(cells) for cells in rows(section(text, number))]
        head = {"area": area, "top": top, "bottom": bottom, **lights(text, light_name)}
        lines = ",\n".join("\t\t" + json.dumps(i) for i in items)
        top_part = "{\n" + ",\n".join(f'\t"{key}": {json.dumps(value)}' for key, value in head.items())
        (HERE / f"{area}.json").write_text(f'{top_part},\n\t"items": [\n{lines}\n\t]\n}}\n')
        print(area, len(items))


if __name__ == "__main__":
    main()
