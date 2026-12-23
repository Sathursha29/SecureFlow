"""Read cgroup v2 counters for explicitly selected Docker workloads."""
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import os
import re

def parse(text):
    targets = {}
    for pair in text.split():
        name, ident = pair.split("=", 1)
        if not re.fullmatch(r"secureflow-[a-zA-Z0-9_.-]+", name) or not re.fullmatch(r"[0-9a-f]{64}", ident):
            raise ValueError("Invalid target")
        targets[name] = ident
    if not targets:
        raise ValueError("No targets. Use scripts/monitoring.sh up")
    return targets

def render(targets, root=Path("/host-cgroup")):
    rows = ["# TYPE secureflow_container_cpu_seconds_total counter",
            "# TYPE secureflow_container_memory_bytes gauge",
            "# TYPE secureflow_container_read_ok gauge"]
    for name, ident in sorted(targets.items()):
        label = '{container="' + name + '"}'
        ok = 0
        for path in (root / "system.slice" / ("docker-" + ident + ".scope"), root / "docker" / ident):
            try:
                stats = dict(line.split() for line in (path / "cpu.stat").read_text().splitlines())
                cpu = int(stats["usage_usec"]) / 1000000
                mem = int((path / "memory.current").read_text())
            except (OSError, ValueError, KeyError):
                continue
            rows.extend([f"secureflow_container_cpu_seconds_total{label} {cpu:.6f}",
                         f"secureflow_container_memory_bytes{label} {mem}"])
            ok = 1
            break
        rows.append(f"secureflow_container_read_ok{label} {ok}")
    return ("\n".join(rows) + "\n").encode()

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/metrics":
            self.send_error(404)
            return
        data = render(self.server.targets)
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

if __name__ == "__main__":
    with HTTPServer(("0.0.0.0", 9126), Handler) as server:
        server.targets = parse(os.environ["SF_TARGETS"])
        server.serve_forever()
