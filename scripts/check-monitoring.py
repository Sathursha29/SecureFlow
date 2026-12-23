"""Check the latest local Prometheus samples after a fresh scrape."""
import json
import time
from urllib.parse import urlencode
from urllib.request import build_opener, ProxyHandler

URL = "http://127.0.0.1:9090/api/v1/query?"
HTTP = build_opener(ProxyHandler({}))
EXPECTED = {
    'up{job="resources"}': 1,
    'secureflow_container_read_ok{job="resources",container="secureflow-patched-hardened-1"}': 1,
    'up{job="prometheus"}': 1,
    'up{job="blackbox"}': 1,
    'up{job="secureflow"}': 1,
    'probe_success{job="secureflow"}': 1,
    'probe_http_status_code{job="secureflow"}': 200,
}


def sample(query):
    with HTTP.open(URL + urlencode({"query": query}), timeout=3) as response:
        rows = json.load(response)["data"]["result"]
    if len(rows) != 1:
        raise ValueError(f"{query} returned {len(rows)} samples")
    return float(rows[0]["value"][1])


def main():
    start = time.time()
    deadline = time.monotonic() + 90
    print("Waiting for fresh Prometheus samples (up to 90s)...", flush=True)
    error = "No samples"
    while time.monotonic() < deadline:
        try:
            for query, expected in EXPECTED.items():
                if sample(f"timestamp({query})") < start:
                    raise ValueError(f"Waiting for a new sample of {query}")
                value = sample(query)
                if value != expected:
                    raise ValueError(f"{query} is {value:g}, expected {expected}")
            if sample('min(secureflow_container_read_ok{job="resources"})') != 1:
                raise ValueError("A cgroup is unavailable. Refresh with monitoring.sh up")
            for metric in ("cpu_seconds_total", "memory_bytes"):
                q = 'secureflow_container_' + metric + '{job="resources",container="secureflow-patched-hardened-1"}'
                if sample(f"timestamp({q})") < start or not sample(q) >= 0:
                    raise ValueError(f"Invalid or missing sample: {q}")
                print(f"PASS {metric} = {sample(q)}")
            for query, value in EXPECTED.items():
                print(f"PASS {query} = {value}")
            print("PASS: SecureFlow monitoring verified")
            return
        except (OSError, ValueError, KeyError, TypeError) as exc:
            error = str(exc)
            time.sleep(3)
    raise SystemExit(f"FAIL: {error}. Run bash scripts/monitoring.sh logs")


if __name__ == "__main__":
    main()
