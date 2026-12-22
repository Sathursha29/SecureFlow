#!/usr/bin/env bash
# Run from any directory. Requires Python 3, Docker Compose and two running services.
cd "$(dirname "$0")/.." || exit 2
command -v python3 >/dev/null || { echo 'Python 3 required' >&2; exit 2; }
exec python3 - <<'PY'
import json, subprocess, sys

def fail(msg):
    print("ERROR:", msg, file=sys.stderr)
    sys.exit(2)

try:
    docker = ["docker"]
    if subprocess.run(["docker", "info"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode:
        docker = ["sudo", "docker"]

    def collect(file, service):
        def run(step, *args):
            p = subprocess.run(docker + list(args), text=True, stdout=subprocess.PIPE)
            if p.returncode:
                fail(f"{service}: {step} failed (exit {p.returncode}). See Docker error above.")
            return p.stdout.strip()

        ids = run("Compose lookup", "compose", "-f", file, "ps", "-q", service).split()
        if len(ids) != 1:
            fail(f"{service}: found {len(ids)} running containers. Check sudo docker compose -f {file} ps -a")
        cid = ids[0]
        print(f"Checking {service} ({cid[:12]})", flush=True)
        info = json.loads(run("inspect", "inspect", "--type", "container", cid))[0]
        h = info["HostConfig"]
        state = info["State"]
        if not state["Running"]:
            fail(f"{service}: container stopped during inspection")
        raw = run("PID 1 status", "exec", cid, "cat", "/proc/1/status")
        fields = {k: v.split() for k, sep, v in (line.partition(":") for line in raw.splitlines()) if sep}
        for k, n in [("Uid",2),("CapEff",1),("NoNewPrivs",1)]:
            if len(fields.get(k,[])) < n:
                fail(f"{service}: missing {k} in /proc/1/status")
        return [(state.get("Health") or {}).get("Status","absent"),
                h["ReadonlyRootfs"], h["Privileged"], h["Memory"], h["NanoCpus"],
                h.get("PidsLimit") or "unset", int(fields["Uid"][1]),
                fields["CapEff"][0], int(fields["NoNewPrivs"][0])]

    base = collect("compose.yaml","current")
    live = collect("compose.hardened.yaml","hardened")
except (OSError, KeyError, IndexError, TypeError, ValueError) as exc:
    fail(f"Could not read Docker data: {exc}")

labels = "Health ReadOnlyRoot Privileged MemoryBytes NanoCPUs PIDLimit MasterUID CapEff NoNewPrivs".split()
targets = ["healthy",True,False,134217728,500000000,100,101,"0000000000000000",1]
print(f"{'Check':<13} {'Current':>16} {'Hardened':>16} {'Target':>16} Result")
for label, old, new, target in zip(labels,base,live,targets):
    print(f"{label:<13} {old!s:>16} {new!s:>16} {target!s:>16} {'PASS' if new==target else 'FAIL'}")
sys.exit(0 if live == targets else 1)
PY
