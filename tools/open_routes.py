"""Build a data-only route library from pinned, publicly licensed source files.

Never imports/executes upstream Lua, account-bound imports, macros or expressions.
Unknown directives are retained as blockers, not silently converted to true.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import urllib.request

from content import lua

ROOT = Path(__file__).resolve().parents[1]
COMMIT = "5fe97c99e3fc1a23363e1dea52088f96e06c6029"
BASE = f"https://raw.githubusercontent.com/RestedXP/RXPGuides/{COMMIT}/"
SOURCES = {
    "Guides/Forever/RestedXP-Skyborne.lua": "87c264e77bb2e5d13b4cb2fbaeda26dc051ee8738e3dbc44323d09243e621689",
    "Guides/forever/Alliance-1-10_NightElf.lua": "6ad85f5751e3a70e791cb1a1aeb4f49eddc4aad422b6cf4db63c901fb9897d44",
    "Guides/forever/Alliance-1-13_Human.lua": "626ef2f972e2caf7be6db1e8647f8a7f2c8a08d6211280aa0bf15a169fb02f36",
    "Guides/forever/Alliance-1-14_DwarfGnome.lua": "ea877e249aa7dbc86727c7ed15267520f8add65af33c2ded175f1dbbd95253b8",
    "Guides/forever/Alliance-11-20.lua": "1bb62c224f6ff6fa6bd98660c94086e19be64aeca42e2da82e93f835459dc5d6",
    "Guides/forever/Horde-01-12_Durotar.lua": "e4e726da8352b117ca7922213060a295e2ea112bd737b0fc3932cc16b31ed5ce",
    "Guides/forever/Horde-01-14_Undead.lua": "5c244fa357087274c6c69916370feb9412afe908ddff103e5a83f67e1b3b3bbf",
    "Guides/forever/Horde-1-12_Mulgore.lua": "f55a50eda950da33f1e8b627ff1738bf786b24c1e60f4953f667d9acce648abd",
    "Guides/forever/Horde-12-22_Barrens.lua": "0701ca58faed2d24abbe09f15afc588a9d99e313e189adc6e06d19f4285bb000",
}
TOKENS = set("Alliance Horde Warrior Paladin Hunter Rogue Priest Shaman Mage Warlock Druid Human Orc Dwarf NightElf Undead Scourge Tauren Gnome Troll Skyborne skip".split())
DECORATION = set("target mob use cast skipgossip skipgossipid gossipoption arrowtext timer emote trainer vendor unitscan".split())
TAGS = set("label completewith sticky loop hidewindow arrowtext disablecheckbox".split())
GUARDS = {"isOnQuest", "isNotOnQuest", "isQuestComplete", "isQuestNotComplete", "isQuestTurnedIn", "isQuestAvailable"}


def clean(text):
    text = re.sub(r"\|T[^|]*\|t|\|A[^|]*\|a", "", text)
    text = re.sub(r"\|cRXP_\w+_|\|c[0-9a-fA-F]{8}|\|r", "", text)
    text = re.sub(r"\|[0-9]+/", "", text)
    return re.sub(r"\s+", " ", text.replace("|", "")).strip()[:900]


def condition(value):
    groups = value.strip().split("/")
    return bool(value.strip()) and all(group.strip() and all(t.lstrip("!") in TOKENS and t.count("!") <= 1
        for t in group.split()) for group in groups)


def split_line(line):
    line = line.split("--", 1)[0].strip()
    main, separator, cond = line.partition("<<")
    return main.strip(), cond.strip() if separator else ""


def point(args):
    parts = args.split(",")
    if len(parts) < 3 or not re.fullmatch(r"\d+", parts[0]):
        return None  # world/named-map coordinates require another explicit converter
    try:
        x, y = float(parts[1]), float(parts[2])
    except ValueError:
        return None
    if int(parts[0]) > 0 and 0 <= x <= 100 and 0 <= y <= 100:
        return {"mapID": int(parts[0]), "x": x / 100, "y": y / 100}


def parse(source, path):
    if len(source.encode("utf-8")) > 2 * 1024 * 1024:
        raise ValueError("Source too large")
    # Only literal RegisterGuide long strings. The surrounding program is NEVER evaluated.
    blocks = re.findall(r"RXPGuides\.RegisterGuide\(\s*\[\[(.*?)\]\]", source, re.S)
    if not blocks or len(blocks) > 80:
        raise ValueError("Unsupported guide container")
    packs, report = [], []
    for block_index, block in enumerate(blocks, 1):
        header, *chunks = re.split(r"(?m)^step\b", block)
        name = re.search(r"(?m)^#name\s+([^\r\n]+)", header)
        levels = name and re.match(r"(\d+)-(\d+)\s", name[1])
        # Internal includes, hardcore/seasonal and alternate XP-rate routes are not
        # interchangeable with the ordinary Forever leveling route.
        if not levels or "#forever" not in header or "#internal" in header or re.search(r"#xprate\s*>", header):
            report.append({"block": block_index, "name": name[1] if name else "?", "excluded": "internal/alternate/nonleveling"})
            continue
        filters = [split_line(line)[1] for line in header.splitlines() if line.strip().startswith("<<")]
        default = re.search(r"(?m)^#defaultfor\s+([^\r\n]+)", header)
        pack = {"id": path.rsplit("/", 1)[-1] + ":" + str(block_index), "name": name[1],
            "minLevel": int(levels[1]), "maxLevel": int(levels[2]), "conditions": filters,
            "defaultFor": default[1].strip() if default else "", "steps": [],
            "source": f"https://github.com/RestedXP/RXPGuides/blob/{COMMIT}/{path}",
            "license": "CC-BY-NC-SA-4.0", "confidence": "published"}
        for index, chunk in enumerate(chunks, 1):
            step_header, _, body = chunk.partition("\n")
            _, step_condition = split_line(step_header)
            row = {"index": index, "conditions": [step_condition] if step_condition else [],
                "actions": [], "points": [], "hints": [], "guards": [], "unsupported": []}
            if step_condition and not condition(step_condition):
                row["unsupported"].append("condition:" + step_condition)
            for original in body.splitlines():
                line, cond = split_line(original)
                if not line:
                    continue
                if cond and not condition(cond):
                    row["unsupported"].append("condition:" + cond)
                if line.startswith((">>", "*", "+")):
                    text = clean(line.lstrip(">*+ "))
                    if text and not text.isdigit():
                        row["hints"].append({"text": text, "condition": cond})
                    continue
                match = re.match(r"([.#])([A-Za-z]\w*)\s*(.*)", line)
                if not match:
                    row["unsupported"].append("syntax")
                    continue
                prefix, command, payload = match.groups()
                args, _, hint = payload.partition(">>")
                args = args.strip()
                if hint and command not in {"accept", "turnin", "complete"}:
                    row["hints"].append({"text": clean(hint), "condition": cond})
                if prefix == "#":
                    if command in TAGS:
                        if cond:
                            row["unsupported"].append("conditional:#" + command)
                        else:
                            row[command] = args or True
                    else:
                        row["unsupported"].append("#" + command)
                elif command in {"accept", "turnin", "complete"}:
                    values = args.split(",")
                    if not values[0].isdigit() or len(values) > (2 if command == "complete" else 1):
                        row["unsupported"].append(command + ":arguments")
                        continue
                    action = {"questID": int(values[0]), "action": "objective" if command == "complete" else command, "condition": cond}
                    if hint:
                        action["hint"] = clean(hint)
                        if command in {"accept", "turnin"}:
                            action["title"] = re.sub(r"^(Accept|Turn in)\s+", "", clean(hint))
                    if command == "complete":
                        if len(values) != 2 or not values[1].isdigit():
                            row["unsupported"].append("complete:objective")
                            continue
                        action["objective"] = int(values[1])
                    row["actions"].append(action)
                elif command == "goto":
                    p = point(args)
                    if p:
                        p["condition"] = cond
                        row["points"].append(p)
                    else:
                        row["unmapped"] = True
                elif command in GUARDS and re.fullmatch(r"\d+", args):
                    row["guards"].append({"kind": command, "id": int(args), "condition": cond})
                elif command not in DECORATION:
                    row["unsupported"].append("." + command)
            # Never associate ambiguous multi-quest/multi-waypoint routes with one
            # arbitrary endpoint. Provider/client coordinates still remain usable.
            if row.get("sticky") and not row.get("completewith"):
                row["unsupported"].append("#sticky:deadline-unknown")
            row["unsupported"] = sorted(set(row["unsupported"]))
            pack["steps"].append(row)
        packs.append(pack)
        report.append({"block": block_index, "name": pack["name"], "steps": len(pack["steps"]),
            "questSteps": sum(bool(s["actions"]) for s in pack["steps"]),
            "supportedQuestSteps": sum(bool(s["actions"]) and not s["unsupported"] for s in pack["steps"]),
            "unsupported": dict(Counter(t for s in pack["steps"] for t in s["unsupported"]))})
    return packs, report


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        raise ValueError("Unexpected upstream redirect")


def fetch(path, digest, download):
    cache = ROOT / ".cache" / "open-routes" / COMMIT / path
    if cache.exists():
        data = cache.read_bytes()
    elif download:
        with urllib.request.build_opener(NoRedirect()).open(BASE + path, timeout=30) as response:
            data = response.read(2 * 1024 * 1024 + 1)
    else:
        raise ValueError("Missing pinned source; use --fetch")
    if len(data) > 2 * 1024 * 1024 or (digest and hashlib.sha256(data).hexdigest() != digest):
        raise ValueError("Source checksum/size mismatch: " + path)
    if not cache.exists():
        cache.parent.mkdir(parents=True, exist_ok=True)
        cache.write_bytes(data)
    return data


def build(download=False, check=False):
    packs, inventory = [], []
    for path, digest in SOURCES.items():
        parsed, report = parse(fetch(path, digest, download).decode("utf-8"), path)
        packs.extend(parsed)
        inventory.append({"path": path, "sha256": digest, "guides": report})
    license_text = fetch("LICENSE", "cb6fc99e7c3c66807b71c8ec52b94a8bca3806e60e27405007624e9d4929e5bd", download)
    if not license_text.startswith(b"Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International"):
        raise ValueError("Unexpected license")
    metadata = {"commit": COMMIT, "author": "RestedXP and RXPGuides contributors", "license": "CC-BY-NC-SA-4.0",
        "licenseURL": "https://creativecommons.org/licenses/by-nc-sa/4.0/", "files": inventory}
    files = {
        ROOT / "QuestPilot/Data/OpenRoutes.lua": ("-- Adapted RestedXP public routes; CC-BY-NC-SA-4.0, NOT MIT.\n"
            "-- See licenses/RestedXP.txt and docs/OPEN_ROUTES.md. Data only; no upstream Lua executed.\n"
            "local _,Q=...\nQ.OpenRoutePacks={\n" + ",\n".join(lua(p) for p in packs) + "\n}\n").encode("utf-8"),
        ROOT / "QuestPilot/licenses/RestedXP.txt": license_text,
        ROOT / "data/open-routes-inventory.json": (json.dumps(metadata, ensure_ascii=False, indent=2) + "\n").encode("utf-8"),
    }
    for path, data in files.items():
        if check:
            if not path.exists() or path.read_bytes() != data:
                raise ValueError("Generated file differs: " + str(path))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
    total = sum(len(p["steps"]) for p in packs)
    supported = sum(bool(s["actions"]) and not s["unsupported"] for p in packs for s in p["steps"])
    print(f"{len(packs)} public guides, {total} source steps, {supported} supported quest steps; {'verified' if check else 'built'}")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--fetch", action="store_true")
    cli.add_argument("--check", action="store_true")
    args = cli.parse_args()
    build(args.fetch, args.check)
