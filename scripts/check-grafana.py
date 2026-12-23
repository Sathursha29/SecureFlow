"""Query the provisioned dashboard through local Grafana without logging credentials."""
import base64
import json
import os
import time
from pathlib import Path
from urllib.request import Request, build_opener, ProxyHandler, HTTPRedirectHandler
from urllib.error import HTTPError


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


BASE = "http://127.0.0.1:3000"
HTTP = build_opener(ProxyHandler({}), NoRedirect())


def get(path, token, payload=None):
    body = json.dumps(payload).encode() if payload else None
    request = Request(BASE + path, data=body, headers={
        "Authorization": "Basic " + token, "Content-Type": "application/json"})
    with HTTP.open(request, timeout=8) as response:
        return json.load(response)


def check(token):
    dash = get("/api/dashboards/uid/secureflow-overview", token)["dashboard"]
    if len(dash["panels"]) != 8:
        raise ValueError("Expected eight panels")
    now = int(time.time() * 1000)
    queries = [dict(panel["targets"][0], refId=chr(65+i), instant=True,
                    range=False, intervalMs=15000, maxDataPoints=200)
               for i, panel in enumerate(dash["panels"])]
    reply = get("/api/ds/query", token, {"from": str(now-300000), "to": str(now),
                                         "queries": queries})["results"]
    for query, panel in zip(queries, dash["panels"]):
        result = reply[query["refId"]]
        frames = result.get("frames", [])
        if result.get("error") or not any(f.get("data", {}).get("values", [[]])[0] for f in frames):
            raise ValueError("Query error or missing data for " + panel["title"])


if __name__ == "__main__":
    password = (Path(os.environ["SF_STATE"]) / "admin-password").read_text().strip()
    token = base64.b64encode(("admin:" + password).encode()).decode()
    print("Checking Grafana and eight Prometheus queries. Allow up to 120 seconds.", flush=True)
    deadline = time.monotonic() + 120
    error = "Not ready"
    while time.monotonic() < deadline:
        try:
            check(token)
            print("PASS: Grafana dashboard and 8 queries returned data")
            print(BASE + "/d/secureflow-overview")
            raise SystemExit(0)
        except HTTPError as exc:
            error = f"Grafana returned HTTP {exc.code}"
            if exc.code in (401, 403):
                break
        except (OSError, ValueError, KeyError, IndexError, TypeError) as exc:
            error = str(exc)
        time.sleep(4)
    raise SystemExit(error + ". Run bash scripts/grafana.sh logs")
