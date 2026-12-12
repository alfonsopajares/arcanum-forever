"""Compare a rendered Icy Veins capture to the actual bundled Lua, without editing it."""
import argparse
from collections import Counter
from datetime import date, datetime
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "work" / "talent-guide-audit.json"
BUILD_INFO = Path(r"C:\Program Files (x86)\World of Warcraft\.build.info")
BASE = "https://www.icy-veins.com/wow-forever/"
sys.path.insert(0, str(ROOT / "work" / "test-runtime"))
from lupa.lua51 import LuaRuntime


def bundled():
    lua = LuaRuntime()
    addon = lua.table()
    lua.execute((ROOT / "Arcanum/Data/Talents.lua").read_text(encoding="utf-8-sig"), "Arcanum", addon)
    plans = {}
    for key, plan in addon.talentBuilds.items():
        identity = (plan.page, plan.section)
        if identity in plans or not plan.author or not plan.revision or not plan.label:
            raise ValueError(f"Missing or duplicate metadata for {key}")
        date.fromisoformat(plan.verified)
        points = [plan.points[i].name.lower().replace("'", "").replace(" ", "-")
                  for i in range(1, len(plan.points) + 1)]
        if len(points) != 51:
            raise ValueError(f"{key} has {len(points)} points")
        plans[identity] = (plan.label, plan.author, points)
    if not plans:
        raise ValueError("No bundled guides")
    return plans


def compare(plans, capture):
    mapping = {}
    caps = {}
    for token in capture["mapping"].split():
        code, name, cap = token.split(":")
        if len(code) != 1 or code in mapping or name in caps or int(cap) < 1:
            raise ValueError(f"Invalid calculator key {token}")
        mapping[code], caps[name] = name, int(cap)
    if len(mapping) != 53:
        raise ValueError("Mage tree size changed or incomplete, inspect calculator")
    pages = capture["pages"]
    if not isinstance(pages, dict):
        raise ValueError("Missing page data")
    issues = []
    for page in sorted({p for p, _ in plans} | set(pages)):
        if page not in pages:
            raise ValueError(f"Guide unavailable: {BASE}{page}")
        author, builds = pages[page]
        if not author or not builds:
            raise ValueError(f"Missing byline or calculators on {page}")
        expected = {section: plan for (p, section), plan in plans.items() if p == page}
        for section, sequence in builds:
            if not section or not isinstance(sequence, str) or len(sequence) != 51:
                raise ValueError(f"Invalid 51-point sequence on {page}#{section}")
            points = [mapping[c] for c in sequence]
            for name, count in Counter(points).items():
                if count > caps[name]:
                    raise ValueError(f"{section}: {name} exceeds {caps[name]} ranks")
            if section not in expected:
                issues.append(f"New or renamed build: {BASE}{page}#{section}")
                continue
            label, old_author, old = expected.pop(section)
            if old_author != author:
                issues.append(f"{label}: author {old_author} -> {author}")
            if points != old:
                changes = [f"{i} {a} -> {b}" for i, (a, b) in enumerate(zip(old, points), 1) if a != b]
                delta = Counter(points)
                delta.subtract(old)
                ranks = ", ".join(f"{n} {d:+d}" for n, d in sorted(delta.items()) if d)
                issues.append(f"{label}: {len(changes)} positions changed. {ranks or 'Order only'}"
                              f"\n  {', '.join(changes)}\n  {BASE}{page}#{section}")
        for section in expected:
            issues.append(f"Missing or renamed build: {BASE}{page}#{section}")
    return issues


def client_version():
    if not BUILD_INFO.exists():
        return None
    header, *rows = BUILD_INFO.read_text(encoding="utf-8-sig").splitlines()
    fields = [name.split("!")[0] for name in header.split("|")]
    for row in rows:
        values = dict(zip(fields, row.split("|")))
        if values.get("Product") == "wowf":
            return values["Version"]
    raise ValueError("Forever client missing from build metadata")


def audit(path=None):
    plans = bundled()
    source = path or CACHE
    capture = json.loads(source.read_text(encoding="utf-8-sig"))
    version = client_version()
    if path:
        # Never refresh an old capture just because the checker was rerun.
        capture["checked"] = datetime.fromtimestamp(path.stat().st_mtime).date().isoformat()
        capture["client"] = version
        CACHE.parent.mkdir(exist_ok=True)
        temp = CACHE.with_suffix(".tmp")
        temp.write_text(json.dumps(capture, indent=2) + "\n", encoding="utf-8")
        temp.replace(CACHE)
    issues = compare(plans, capture)
    print(f"Talent audit {capture['checked']}: {len(capture['pages'])} pages, "
          f"{len(plans)} bundled guides, {51 * len(plans)} point positions")
    if capture["checked"] != date.today().isoformat():
        issues.append("No fresh capture today. Follow the guide audit in DEVELOPMENT.md.")
    if version and capture.get("client") != version:
        issues.append(f"Client changed to {version}. Recheck guide data after patching.")
    if issues:
        print("\n".join(issues))
        return 1
    print("All authors, allocations and point orders match.")
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--urls", action="store_true")
    group.add_argument("--capture", type=Path, help="Check and cache fresh rendered guide data")
    args = parser.parse_args()
    try:
        if args.urls:
            print(json.dumps(sorted({BASE + page for page, _ in bundled()})))
            return 0
        return audit(args.capture)
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        print(f"Talent audit incomplete: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
