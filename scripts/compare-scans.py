#!/usr/bin/env python3
"""Check the three local Trivy exports against the recorded SecureFlow run."""
import json
import sys
from pathlib import Path

folder = Path(__file__).resolve().parents[1] / "docs/security"
packages = {"busybox", "busybox-binsh", "ssl_client"}
cves = {"CVE-2026-124747", "CVE-2026-140044", "CVE-2026-38754"}
baseline = {(pkg, cve, "HIGH", "1.37.0-r31") for pkg in packages for cve in cves}


def parse(name):
    report = json.loads((folder / (name + ".json")).read_text())
    if Path(report["ArtifactName"]).name != name + ".tar":
        raise ValueError("unexpected archive name")
    if report["Metadata"]["OS"]["Family"] != "alpine":
        raise ValueError("expected Alpine metadata")
    results = report["Results"]
    if not any(r.get("Class") == "os-pkgs" and r.get("Type") == "alpine" for r in results):
        raise ValueError("no Alpine OS package result")
    rows = []
    for result in results:
        vulns = result.get("Vulnerabilities", [])
        if not isinstance(vulns, list):
            raise ValueError("invalid vulnerability list")
        for item in vulns:
            severity = item["Severity"]
            if severity not in ("HIGH", "CRITICAL"):
                raise ValueError("expected a HIGH,CRITICAL export")
            rows.append((item["PkgName"], item["VulnerabilityID"], severity, item["InstalledVersion"]))
    return rows


matched = True
print("Image        HIGH  CRITICAL  Unique IDs  Recorded run")
for name in ("original", "hardened", "patched"):
    try:
        rows = parse(name)
        target = set() if name == "patched" else baseline
        same = len(rows) == len(target) and set(rows) == target
        unique = len({r[1] for r in rows})
    except (ValueError, OSError, KeyError, TypeError, AttributeError) as error:
        print(f"ERROR in {name}.json: {error}", file=sys.stderr)
        sys.exit(2)
    high = sum(row[2] == "HIGH" for row in rows)
    print(f"{name:<11} {high:>5} {len(rows)-high:>9} {unique:>11}  {'MATCH' if same else 'REVIEW'}")
    matched = matched and same
sys.exit(0 if matched else 1)
