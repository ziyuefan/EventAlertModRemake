# -*- coding: utf-8 -*-
"""
EventAlertMod Forever 1.60.1 (Classic 60) Wowhead Classic Spell Verifier
Verifies all 9 Classic classes' core spells, procs, debuffs, cooldowns,
and classic raid trinkets/enchants/world buffs against live Wowhead Classic
(https://nether.wowhead.com/classic/tooltip/spell/<id>).
Outputs candidate verification JSON to .AI/Data/wow_forever_spells.json
(never referenced by TOC or addon Lua directly).
"""
import json
import os
import re
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed

if sys.stdout and hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if sys.stderr and hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

GOVERNANCE_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(GOVERNANCE_ROOT, "Data")
OUT_FILE = os.path.join(DATA_DIR, "wow_forever_spells.json")

# Curated Classic 60 / Forever 1.60.1 spell IDs across all 9 classes + GENERAL
CURATED_FOREVER_IDS = {
    "WARRIOR": [
        # Arms / Fury / Protection / Core
        11585, 20662, 14202, 16282, 12292, 2565, 18499,
        12328, 1719, 871, 12975, 20230, 11578, 11574,
        11567, 11597, 25289, 11556, 20559, 6552, 6572, 23920,
    ],
    "PALADIN": [
        # Holy / Protection / Retribution / Core
        20137, 20182, 20059, 20216, 642, 25771, 1022,
        1044, 6940, 20925, 20375, 20166, 20165, 20164,
        20271, 10308, 10326, 25290, 25898, 19888, 20066,
    ],
    "HUNTER": [
        # Beast Mastery / Marksmanship / Survival / Core
        19556, 19625, 3045, 19263, 20906, 19574, 19577,
        20904, 14325, 14305, 13809, 14311, 20900, 19306,
        24133, 19236, 5384, 19801, 19503, 14266, 14287,
    ],
    "ROGUE": [
        # Assassination / Combat / Subtlety / Core
        14251, 14149, 13750, 13877, 6774, 5277, 14177,
        14185, 2983, 11305, 1856, 2094, 1766, 8643,
        11286, 11269, 11297, 11275, 11198, 14183,
    ],
    "PRIEST": [
        # Discipline / Holy / Shadow / Core
        17941, 15338, 10060, 1006, 6788, 14751, 10901,
        10958, 10890, 15487, 15473, 15286, 15257, 10917,
        10947, 10929, 10961, 10965, 25315, 27841,
    ],
    "SHAMAN": [
        # Elemental / Enhancement / Restoration / Core
        16246, 16280, 17116, 10432, 16166, 16190, 17364,
        16322, 16274, 10414, 10448, 10438, 10614, 25357,
        10400, 10463, 10497, 25908, 16237, 8143,
    ],
    "MAGE": [
        # Arcane / Fire / Frost / Core
        12536, 12042, 12043, 11129, 11426, 22959, 11958,
        12472, 27619, 11113, 10187, 10177, 10207, 10199,
        12826, 12051, 10220, 10174, 10151, 10202,
    ],
    "WARLOCK": [
        # Affliction / Demonology / Destruction / Core
        17941, 17800, 18708, 18288, 18881, 18271, 11719,
        11722, 11713, 11708, 11717, 11672, 11689, 11668,
        18265, 19028, 17962, 11743, 25311, 17926,
    ],
    "DRUID": [
        # Balance / Feral / Restoration / Core
        16870, 17116, 5229, 9846, 22812, 29166, 16813,
        16886, 17007, 16979, 9858, 9853, 9835, 9896,
        9881, 9892, 9910, 9904, 25299, 25297, 24977,
    ],
    "GENERAL": [
        # Classic Weapon Enchants / Raid Trinkets / World Buffs / Forever Features
        20007, 20004, 24427, 16954, 15600, 23723, 24658,
        25891, 28866, 22888, 16609, 24425, 15366, 22817,
        22818, 22820, 17538, 17539, 17549, 24363,
    ],
}


def clean_html(html_str):
    if not html_str:
        return ""
    text = re.sub(r"<br\s*/?>", "\n", html_str)
    text = re.sub(r"<[^>]+>", "", text)
    text = text.replace("&nbsp;", " ").replace("&lt;", "<").replace("&gt;", ">").replace("&amp;", "&")
    return " ".join(l.strip() for l in text.split("\n") if l.strip())


def fetch_classic_spell(sid):
    out = {"spell_id": sid, "valid": False}
    for loc_key, lid in [("tw", 10), ("en", 0)]:
        url = f"https://nether.wowhead.com/classic/tooltip/spell/{sid}?locale={lid}"
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        for attempt in range(2):
            try:
                with urllib.request.urlopen(req, timeout=8) as r:
                    d = json.loads(r.read().decode("utf-8"))
                    name = d.get("name", "")
                    buff_raw = d.get("buff", "")
                    tt_raw = d.get("tooltip", "")
                    out[loc_key] = {
                        "name": name,
                        "icon": d.get("icon", ""),
                        "has_aura": bool((buff_raw or "").strip()),
                        "buff_text": clean_html(buff_raw),
                        "description": clean_html(tt_raw),
                    }
                    if name:
                        out["valid"] = True
                    break
            except Exception as e:
                out[f"{loc_key}_error"] = str(e)
                time.sleep(0.2 * (attempt + 1))
    return out


def main():
    start = time.time()
    all_ids = sorted({sid for lst in CURATED_FOREVER_IDS.values() for sid in lst})
    print(f"Verifying {len(all_ids)} unique Classic/Forever spells against Wowhead Classic...")

    results = {}
    with ThreadPoolExecutor(max_workers=14) as ex:
        futs = {ex.submit(fetch_classic_spell, sid): sid for sid in all_ids}
        done = 0
        for f in as_completed(futs):
            rec = f.result()
            results[rec["spell_id"]] = rec
            done += 1
            if done % 40 == 0 or done == len(all_ids):
                print(f"  Progress: {done}/{len(all_ids)} [{time.time() - start:.1f}s]")

    valid_count = sum(1 for r in results.values() if r.get("valid"))
    invalid = []
    for cls, sids in CURATED_FOREVER_IDS.items():
        for sid in sids:
            r = results.get(sid, {})
            if not r.get("valid"):
                invalid.append((cls, sid, r.get("en_error", r.get("tw_error", "empty"))))

    os.makedirs(DATA_DIR, exist_ok=True)
    payload = {
        "source": "https://nether.wowhead.com/classic/tooltip/spell",
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "total_unique": len(all_ids),
        "valid_count": valid_count,
        "invalid_count": len(invalid),
        "classes": CURATED_FOREVER_IDS,
        "spells": [results[sid] for sid in all_ids],
    }
    with open(OUT_FILE, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)

    print(f"\nWrote {OUT_FILE}: valid={valid_count}/{len(all_ids)}, invalid={len(invalid)}")
    for cls, sid, err in invalid:
        print(f"  INVALID [{cls}] {sid}: {err}")


if __name__ == "__main__":
    main()
