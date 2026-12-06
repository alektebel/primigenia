#!/usr/bin/env python3
"""Build the Primigenia field guide: docs/field-guide/guide.json + index.html.

Reads lore/creatures, lore/flora, lore/foodweb/primigenia.json,
lore/worlds/primigenia.json and docs/plans/world-atlas.md (sites, organs).
Run from anywhere: python3 tools/lore/field_guide.py
"""
import glob, json, os, re, unicodedata

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
WORLD = "primigenia"


def load(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f:
        return json.load(f)


def norm(s):
    s = unicodedata.normalize("NFD", s.lower())
    return re.sub(r"[^a-z0-9_]", "", "".join(c for c in s if not unicodedata.combining(c)))


def clip(s, n):
    s = " ".join((s or "").split())
    if len(s) <= n:
        return s
    cut = s[: n - 1]
    dot = cut.rfind(". ")
    if dot > n * 0.5:
        return cut[: dot + 1]
    return cut.rsplit(" ", 1)[0].rstrip(",;:") + "…"


def parse_atlas():
    """Return (sites, organs): sites by habitat id, organs by species id."""
    path = os.path.join(ROOT, "docs/plans/world-atlas.md")
    sites, organs = {}, {}
    try:
        text = open(path, encoding="utf-8").read()
    except OSError:
        return sites, organs
    hab_keys = {  # keyword in the site cell -> foodweb habitat ids
        "valley": ["meadow", "spring"], "desert": ["desert"], "dune": ["desert"],
        "canyon": ["canyon"], "ojal basin": ["forest"], "cliffs": ["cliffs"],
        "frost mesa": ["tundra"], "spine": ["highlands"], "volcano": ["vents"],
        "reef": ["shore", "shallows"], "lava-tube": ["caves"], "sky": ["sky"],
    }
    for line in text.splitlines():
        if not re.match(r"^\| (\d+[ab]?|C|S) \|", line):
            continue
        c = [x.strip() for x in line.strip().strip("|").split("|")]
        if len(c) < 8:
            continue
        site = re.sub(r"\*\*", "", c[1])
        apex = re.sub(r"\*\*|\(.*?\)", "", c[3]).strip(" ;")
        low = site.lower()
        for k, hs in hab_keys.items():
            if k in low:
                for h in hs:
                    sites.setdefault(h, {"site": re.sub(r"\s*\(.*?\)", "", site).strip(), "apex": apex})
        for part in re.split(r";", c[6]):
            m = re.match(r"\s*(.+?)\s*\((?:from )?([A-Z][\wÀ-ſ]+)(?: line)?(?:, A\d+)?\)", part)
            if m:
                organs.setdefault(norm(m.group(2)), []).append(re.sub(r"\s*★", "", m.group(1)).strip())
    return sites, organs


def main():
    fw = load("lore/foodweb/primigenia.json")
    world = load("lore/worlds/primigenia.json")
    members = fw["members"]
    sites, organs = parse_atlas()

    eaten_by = {k: [] for k in members}
    for k, m in members.items():
        for e in m.get("eats", []):
            if e in eaten_by:
                eaten_by[e].append(k)

    recs = []
    srcs = [("fauna", p) for p in sorted(glob.glob(os.path.join(ROOT, "lore/creatures/*.json")))]
    srcs += [("flora", p) for p in sorted(glob.glob(os.path.join(ROOT, "lore/flora/*.json")))]
    for kind, p in srcs:
        d = json.load(open(p, encoding="utf-8"))
        if d.get("world") != WORLD:
            continue
        sid = d["id"]
        m = members.get(sid, {})
        spawn = m.get("spawn", {})
        habs = list(m.get("habitats") or [])
        if not habs:
            habs = []
        biome = max(spawn, key=spawn.get) if spawn else (habs[0] if habs else "unplaced")
        chains = d.get("chains") or []
        skills = []
        for c in chains:
            s = c.get("skill")
            if isinstance(s, dict):
                n = (s.get("name") or {})
                skills.append(n.get("en") or n.get("es") or s.get("id"))
        weak = clip(chains[0].get("weakness", ""), 160) if chains else ""
        niche = d.get("niche") or {}
        name = d.get("name") or {}
        body = d.get("body") if kind == "fauna" else d.get("summary")
        rec = {
            "id": sid,
            "name_es": name.get("es") or name.get("en") or sid,
            "name_en": name.get("en") or name.get("es") or sid,
            "status": d.get("status", "draft"),
            "kind": kind,
            "biome": biome,
            "habitats": habs,
            "trophic": m.get("level") or niche.get("trophic") or "",
            "role": m.get("role") or niche.get("role") or "",
            "eats": [e for e in m.get("eats", []) if e in members],
            "eats_other": [e for e in m.get("eats", []) if e not in members],
            "eaten_by": sorted(eaten_by.get(sid, [])),
            "temperament": clip(d.get("temperament", ""), 200),
            "body": clip(body, 300),
            "skills": [s for s in skills if s],
            "weakness": weak,
            "organ": organs.get(norm(sid)) or [],
        }
        recs.append(rec)

    order = fw.get("habitats", [])
    biomes = []
    for h in order:
        s = sites.get(h, {})
        biomes.append({"id": h, "site": s.get("site", ""), "apex": s.get("apex", "")})
    for r in recs:
        if r["biome"] not in order and r["biome"] not in [b["id"] for b in biomes]:
            biomes.append({"id": r["biome"], "site": "", "apex": ""})

    out = {
        "world": WORLD,
        "world_name": (world.get("name") or {}).get("en", "Primigenia"),
        "biomes": biomes,
        "species": recs,
    }
    outdir = os.path.join(ROOT, "docs/field-guide")
    os.makedirs(outdir, exist_ok=True)
    with open(os.path.join(outdir, "guide.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write("\n")
    blob = json.dumps(out, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    tpl = open(os.path.join(os.path.dirname(__file__), "field_guide_template.html"), encoding="utf-8").read()
    with open(os.path.join(outdir, "index.html"), "w", encoding="utf-8") as f:
        f.write(tpl.replace("__GUIDE_JSON__", blob))
    cnt = {}
    for r in recs:
        cnt.setdefault(r["biome"], {"fauna": 0, "flora": 0})[r["kind"]] += 1
    print(sum(r["kind"] == "fauna" for r in recs), "fauna,", sum(r["kind"] == "flora" for r in recs), "flora")
    for b, c in cnt.items():
        print(" ", b, c)


if __name__ == "__main__":
    main()
