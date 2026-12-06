"""Validate JSON observations / compile reviewed JSON content; never execute input Lua."""
import argparse
import json
import math
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
LIMIT = 4 * 1024 * 1024
CONFIDENCE = {"verified", "transferred", "observed", "inferred", "published"}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def identifier(value):
    return type(value) is int and 0 < value < 2147483647


def number(value):
    return type(value) in (int, float) and math.isfinite(value)


def string(value, length=2000):
    return isinstance(value, str) and 0 < len(value) <= length and not re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", value)


def depth_check(value, depth=0):
    require(depth <= 16, "Input nesting exceeds limit")
    if isinstance(value, dict):
        require(len(value) <= 5000, "Too many object entries")
        for v in value.values():
            depth_check(v, depth + 1)
    elif isinstance(value, list):
        require(len(value) <= 5000, "Too many list entries")
        for v in value:
            depth_check(v, depth + 1)
    elif isinstance(value, float):
        require(math.isfinite(value), "Non-finite number")
    elif isinstance(value, str):
        require(len(value) <= 10000, "String exceeds limit")


def read_json(path):
    require(path.suffix.lower() == ".json", "Only .json input is accepted, never SavedVariables Lua")
    require(path.stat().st_size <= LIMIT, "Input exceeds 4 MiB")
    def pairs(entries):
        result = {}
        for key, value in entries:
            require(key not in result, "Duplicate JSON key")
            result[key] = value
        return result
    value = json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=pairs)
    depth_check(value)
    return value


def location(point):
    require(isinstance(point, dict) and set(point) <= {"mapID", "x", "y", "confidence", "entity", "entityID"}, "Invalid coordinate fields")
    require(identifier(point.get("mapID")) and all(number(point.get(k)) and 0 <= point[k] <= 1 for k in ("x", "y")), "Coordinates must be normalized and have a map ID")
    if "confidence" in point:
        require(point["confidence"] in CONFIDENCE | {"live"}, "Invalid coordinate confidence")


def validate_pack(pack):
    require(isinstance(pack, dict) and set(pack) <= {"format", "schema", "name", "source", "build", "confidence", "evidence", "quests", "routes", "transport"}, "Unknown pack fields")
    require(pack.get("format") == "QuestPilotPack" and pack.get("schema") == 1, "Unsupported pack format")
    require(string(pack.get("name"), 100) and string(pack.get("source")), "Name and source are required")
    require(isinstance(pack.get("build"), str) and re.fullmatch(r"\d+\.\d+\.\d+\.\d+", pack["build"]), "Exact client build required")
    require(pack.get("confidence") in CONFIDENCE, "Invalid confidence")
    if pack["confidence"] == "verified":
        require(isinstance(pack.get("evidence"), list) and 1 <= len(pack["evidence"]) <= 50 and all(string(e) for e in pack["evidence"]), "Verified content requires review evidence")
    quests = pack.get("quests", {})
    require(isinstance(quests, dict) and len(quests) <= 2000, "At most 2000 quest records per pack")
    ids = {"parent", "nextQuest", "breadcrumb", "untilCompleted", "startsWith", "disabledBy", "requiredSpell", "sourceItem"}
    lists = {"preAll", "preAny", "exclusive", "requiredItems"}
    numeric = {"minLevel", "maxLevel", "level", "raceMask", "classMask", "xp"}
    booleans = {"repeatable", "otherRequirements", "important", "safeAccept", "safeTurnin"}
    points = {"locations", "pickupLocations", "turninLocations"}
    allowed = ids | lists | numeric | booleans | points | {"name", "faction", "dungeon", "dungeonPOIs", "skill", "minRep", "maxRep", "sourceURL", "hint", "objectiveType", "guidance", "objectiveNpcs"}
    for key, fact in quests.items():
        require(isinstance(key, str) and key.isascii() and key.isdigit() and identifier(int(key)) and str(int(key)) == key, "Canonical numeric quest ID required")
        require(isinstance(fact, dict) and set(fact) <= allowed, f"Unknown fields in quest {key}")
        for field, value in fact.items():
            if field in ids:
                require(identifier(value), "Invalid requirement ID")
            elif field in lists:
                require(isinstance(value, list) and len(value) <= 100 and all(identifier(abs(v)) if type(v) is int and field in {"preAll", "preAny"} else identifier(v) for v in value), "Invalid requirement list")
            elif field in numeric:
                require(number(value) and 0 <= value <= 2**40, "Invalid numeric field")
            elif field in booleans:
                require(type(value) is bool, "Boolean field required")
            elif field in points:
                require(isinstance(value, list) and len(value) <= 160, "Too many locations")
                for p in value:
                    location(p)
            elif field in {"skill", "minRep", "maxRep"}:
                require(isinstance(value, list) and len(value) == 2 and identifier(value[0]) and number(value[1]), "Invalid skill/reputation requirement")
            elif field == "dungeonPOIs":
                require(isinstance(value, list) and len(value) <= 50, "Too many dungeon points")
                for poi in value:
                    require(isinstance(poi, dict) and set(poi) <= {"name", "landmark", "floor", "action", "location", "confidence"}, "Invalid dungeon point")
                    require(string(poi.get("name")) and string(poi.get("landmark")), "Dungeon point needs a name and landmark")
                    require(poi.get("action") in {"item", "use", "talk", "kill", "objective"}, "Invalid dungeon action")
                    require(poi.get("confidence") in CONFIDENCE, "Point confidence required")
                    if "location" in poi:
                        location(poi["location"])
                    if "floor" in poi:
                        require(string(poi["floor"], 100), "Invalid floor")
            elif field == "guidance":
                require(isinstance(value, dict) and set(value) <= {"accept", "objective", "turnin"}, "Invalid guidance actions")
                for action, step in value.items():
                    require(isinstance(step, dict) and set(step) <= {"text", "destination"} and "text" in step, "Invalid guidance step")
                    if action == "objective":
                        require(fact.get("objectiveType") in {"item", "monster", "object"}, "Guidance needs an objective type binding")
                    for translations in step.values():
                        require(isinstance(translations, dict) and set(translations) <= {"ruRU", "enUS"} and "enUS" in translations, "Guidance needs English fallback")
                        require(all(string(s, 360) and "|" not in s for s in translations.values()), "Invalid guidance text")
            elif field == "objectiveNpcs":
                require(fact.get("objectiveType") in {"item", "monster", "object"}, "NPC markers need an objective binding")
                require(isinstance(value, list) and len(value) <= 30, "Too many NPC markers")
                for row in value:
                    require(isinstance(row, dict) and set(row) == {"id", "action"} and identifier(row["id"]) and row["action"] in {"loot", "interact", "objective"}, "Invalid NPC marker")
            elif field == "faction":
                require(value in {"Horde", "Alliance"}, "Invalid faction")
            elif field == "objectiveType":
                require(value in {"item", "monster", "object"}, "Invalid objective type")
            elif field == "sourceURL":
                require(string(value, 500) and re.fullmatch(r"https://[a-zA-Z0-9.-]+/[^\s<>\"|]*", value), "Invalid source URL")
            elif field == "dungeon":
                require(value in {"rfc", "wc"}, "Unknown dungeon")
            else:
                require(string(value), "Invalid name")
        if fact.get("safeAccept") or fact.get("safeTurnin") or fact.get("important"):
            require(pack["confidence"] == "verified", "Automation and unlock priorities require verified content")
    # Cycles in authored prerequisites are errors, not instructions to loop at runtime.
    visited, active = set(), set()
    def visit(key):
        require(key not in active, "Cyclic authored prerequisites")
        if key in visited or key not in quests:
            return
        active.add(key)
        for field in ("preAll", "preAny"):
            for req in quests[key].get(field, []):
                visit(str(abs(req)))
        active.remove(key)
        visited.add(key)
    for key in quests:
        visit(key)
    routes = pack.get("routes", [])
    require(isinstance(routes, list) and len(routes) <= 30, "Too many route segments")
    for route in routes:
        require(isinstance(route, dict) and set(route) <= {"name", "minLevel", "maxLevel", "classMask", "raceMask", "steps"} and string(route.get("name"), 100), "Invalid route")
        require(isinstance(route.get("steps"), list) and 1 <= len(route["steps"]) <= 48, "Route needs 1–48 steps")
        for field in ("minLevel", "maxLevel", "classMask", "raceMask"):
            if field in route:
                require(identifier(route[field]), "Invalid route restriction")
        for step in route["steps"]:
            require(isinstance(step, dict) and set(step) <= {"questID", "action", "seconds"}, "Invalid route step fields")
            require(identifier(step.get("questID")) and step.get("action") in {"accept", "objective", "turnin"}, "Invalid route step")
            require(number(step.get("seconds")) and 0 < step["seconds"] <= 7200, "Measured step time required")
    graphs = pack.get("transport", [])
    require(isinstance(graphs, list) and len(graphs) <= 4, "Too many transport graphs")
    for graph in graphs:
        require(isinstance(graph, dict) and set(graph) == {"nodes", "edges"}, "Invalid transport graph")
        require(isinstance(graph["nodes"], dict) and 1 <= len(graph["nodes"]) <= 24, "Graph needs 1–24 nodes")
        for key, point in graph["nodes"].items():
            require(re.fullmatch(r"[a-zA-Z0-9_-]{1,48}", key), "Invalid node ID")
            location(point)
        require(isinstance(graph["edges"], list) and len(graph["edges"]) <= 80, "Too many edges")
        for edge in graph["edges"]:
            require(isinstance(edge, dict) and set(edge) <= {"from", "to", "seconds", "verified", "flightID", "spellID", "hearth"}, "Invalid edge fields")
            require(edge.get("from") in graph["nodes"] and edge.get("to") in graph["nodes"], "Unknown edge node")
            require(number(edge.get("seconds")) and 0 <= edge["seconds"] <= 7200 and type(edge.get("verified")) is bool, "Invalid edge cost/proof")
            for field in ("flightID", "spellID"):
                if field in edge:
                    require(identifier(edge[field]), "Invalid transport restriction")
            if "hearth" in edge:
                require(type(edge["hearth"]) is bool, "Invalid hearth restriction")
    return pack


def lua(value):
    if value is None:
        return "nil"
    if type(value) is bool:
        return "true" if value else "false"
    if number(value):
        return repr(value)
    if isinstance(value, str):
        return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t") + '"'
    if isinstance(value, list):
        return "{" + ",".join(lua(v) for v in value) + "}"
    if isinstance(value, dict):
        return "{" + ",".join("[" + lua(k) + "]=" + lua(v) for k, v in sorted(value.items(), key=lambda x: str(x[0]))) + "}"
    raise ValueError("Unsupported value")


def compile_pack(pack):
    validate_pack(pack)
    data = {k: v for k, v in pack.items() if k not in {"format", "schema", "routes", "transport"}}
    data["quests"] = {int(k): v for k, v in pack.get("quests", {}).items()}
    lines = ["-- Generated from validated JSON. Review before installing.", "local _,Q=...", "Q.packs[#Q.packs+1]=" + lua(data)]
    for collection, target in (("routes", "RoutePacks"), ("transport", "TravelGraphs")):
        lines.append(f"Q.{target}=Q.{target} or {{}}")
        for record in pack.get(collection, []):
            row = dict(record, build=pack["build"], confidence=pack["confidence"], source=pack["source"])
            lines.append(f"Q.{target}[#Q.{target}+1]=" + lua(row))
    return "\n".join(lines) + "\n"


def review_observations(data):
    require(isinstance(data, dict) and data.get("format") == "QuestPilotObservations" and data.get("schema") == 1, "Unsupported observations")
    records = data.get("records")
    if records == {}:
        records = []  # WoW's empty Lua table has no intrinsic array type.
    require(isinstance(records, list) and len(records) <= 1000, "At most 1000 observations")
    result = {}
    for row in records:
        require(isinstance(row, dict) and row.get("kind") in {"accepted", "turnedIn", "removed", "offered", "progress"}, "Invalid observation kind")
        require(identifier(row.get("questID")) and string(row.get("build"), 50), "Invalid observation ID/build")
        if row.get("position") is not None:
            location(row["position"])
        key = f"{row['build']}:{row['questID']}"
        item = result.setdefault(key, {"events": {}, "playerPositions": [], "status": "needs-human-review"})
        kind = row["kind"]
        item["events"][kind] = item["events"].get(kind, 0) + 1
        if row.get("position") and len(item["playerPositions"]) < 10:
            item["playerPositions"].append(row["position"])
    return {"notice": "Not exact NPC positions; no prerequisite or completion-time inference.", "quests": result}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["compile", "review"])
    parser.add_argument("input", type=Path)
    args = parser.parse_args()
    data = read_json(args.input)
    cache = ROOT / ".cache"
    cache.mkdir(exist_ok=True)
    output = cache / ("reviewed-pack.lua" if args.command == "compile" else "observation-review.json")
    require(not output.exists(), f"Output already exists: {output}; retain or rename it before another run")
    value = compile_pack(data) if args.command == "compile" else json.dumps(review_observations(data), ensure_ascii=False, indent=2)
    output.write_text(value, encoding="utf-8")
    print(output)


if __name__ == "__main__":
    main()
