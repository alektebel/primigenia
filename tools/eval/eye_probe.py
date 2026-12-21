"""Run after python3 tools/media/eyes.py stats. Exit nonzero on any new failure."""
from collections import Counter
import argparse
import csv
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
WORK = HERE.parents[1] / "build/eyes"
RULES = json.loads((HERE / "looks/eyes.json").read_text())


def read(stage, mode):
    rows = json.loads((WORK / f"{stage}{mode}.json").read_text())
    by_key = {(row["id"], row["tier"]): row for row in rows}
    expected = {(name, tier) for name in RULES["kind"] for tier in ("high", "low")}
    if len(rows) != len(expected) or set(by_key) != expected:
        raise ValueError(f"{stage}{mode} has missing, extra or duplicate fixtures")
    return by_key


def passes(rule, row, old):
    key = rule["metric"]
    value = row.get(key)
    if value is None:
        return False
    if key == "kind":
        return value == RULES["kind"][row["id"]]
    if key == "draws":
        return value <= old["draws"]
    if "equals" in rule:
        return value == rule["equals"]
    if "max" in rule:
        return 0 < value <= rule["max"][row["tier"]]
    lo, hi = rule["range"]
    return lo <= value <= hi


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, help="Write the measured before/after rows")
    args = parser.parse_args()
    evidence = []
    failed = Counter()
    count = 0
    for mode in (0, 1):
        before = read("before", mode)
        after = read("after", mode)
        count += len(after)
        for key, row in after.items():
            for stage, sample in (("before", before[key]), ("after", row)):
                evidence.append({"mouth": mode, "stage": stage, **sample})
            for rule in RULES["rules"]:
                for stage, sample in (("before", before[key]), ("after", row)):
                    if not passes(rule, sample, before[key]):
                        metric = rule["metric"]
                        failed[stage, metric] += 1
                        if stage == "after":
                            print(f"FAIL mouth={mode} {key} {metric}={sample.get(metric)}")
    if args.csv:
        columns = ["mouth", "stage", "id", "tier", "nearest"] + [
            rule["metric"] for rule in RULES["rules"]
        ]
        with args.csv.open("w", newline="") as output:
            writer = csv.DictWriter(output, columns, lineterminator="\n")
            writer.writeheader()
            for row in evidence:
                writer.writerow({k: round(v, 6) if isinstance(v, float) else v
                                 for k, v in row.items()})
    print(f"Pass counts out of {count}  before  after")
    for rule in RULES["rules"]:
        key = rule["metric"]
        print(f"{key:24s} {count-failed['before',key]:4} {count-failed['after',key]:6}")
    if not all(failed["before", key] for key in ("brow", "cover")):
        raise ValueError("Baseline failed to exercise both negative controls")
    return int(any(n for (stage, _), n in failed.items() if stage == "after"))


if __name__ == "__main__":
    raise SystemExit(main())
