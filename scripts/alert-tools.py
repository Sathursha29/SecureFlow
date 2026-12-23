import datetime as dt
import getpass
import json
import os
from pathlib import Path
import re
import secrets
import sys
import time
import urllib.request as web

local = web.build_opener(web.ProxyHandler({}))


def api(port, path, data=None):
    req = web.Request(f"http://127.0.0.1:{port}{path}",
                      None if data is None else json.dumps(data).encode(),
                      {"Content-Type": "application/json"})
    with local.open(req, timeout=4) as response:
        return json.loads(response.read() or b"{}")


def check():
    expected = {"SecureFlow" + n for n in
                ("Down", "ProbeMissing", "MetricsMissing", "HighCPU", "HighMemory")}
    for _ in range(45):
        try:
            api(9093, "/api/v2/status")
            rules = api(9090, "/api/v1/rules")["data"]["groups"]
            good = {r["name"] for g in rules if g["name"] == "secureflow"
                    for r in g["rules"] if r["health"] == "ok"}
            active = api(9090, "/api/v1/alertmanagers")["data"]["activeAlertmanagers"]
            if expected <= good and any("://alertmanager:9093/" in a["url"] for a in active):
                print("PASS: 5 rules evaluated and Alertmanager registered")
                return
        except (OSError, ValueError, KeyError):
            pass
        time.sleep(2)
    sys.exit("Check Prometheus /rules and Alertmanager readiness on port 9093")


def pair():
    if not sys.stdin.isatty():
        sys.exit("Run in an interactive Ubuntu terminal")
    token = getpass.getpass("New dedicated Telegram bot token (hidden): ").strip()
    if not re.fullmatch(r"[0-9]+:[A-Za-z0-9_-]{25,}", token):
        sys.exit("Invalid token format")
    code = "pair-" + secrets.token_hex(6)
    print("Send this exact text privately to your new bot within 2 minutes:", code, flush=True)
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        try:
            with local.open("https://api.telegram.org/bot" + token + "/getUpdates?timeout=4",
                            timeout=12) as response:
                updates = json.load(response)["result"]
        except Exception:
            sys.exit("Pairing failed. Check network, token and that this dedicated bot has no webhook.")
        for update in updates:
            msg = update.get("message", {})
            chat = msg.get("chat", {})
            if (msg.get("text") == code and chat.get("type") == "private"
                    and type(chat.get("id")) is int and chat["id"] == msg.get("from", {}).get("id")):
                cfg = Path("monitoring/alerts/alertmanager.yml").read_text() + """
    telegram_configs:
      - bot_token_file: /run/sf/token
        chat_id: %d
        send_resolved: true
        parse_mode: ""
        message: |-
          SecureFlow {{ .Status | toUpper }}
          {{ range .Alerts }}{{ .Labels.alertname }} {{ .Labels.container }} {{ .Labels.job }}
          {{ .Annotations.summary }}
          {{ end }}
""" % chat["id"]
                folder = Path(os.environ["SF_ALERT_DIR"])
                for name, data in (("token", token), ("alertmanager.yml", cfg)):
                    tmp = folder / secrets.token_hex(12)
                    with tmp.open("x") as f:
                        f.write(data)
                    tmp.replace(folder / name)
                print("Private chat paired. Verify delivery using the test command.")
                return
        time.sleep(1)
    sys.exit("Pairing expired. Run telegram again.")


def test():
    now = dt.datetime.now(dt.timezone.utc)
    label = "SecureFlowTest" + secrets.token_hex(3)
    alert = {"labels": {"alertname": label, "severity": "info"},
             "annotations": {"summary": "Synthetic delivery test. No outage."},
             "startsAt": now.isoformat(), "endsAt": (now + dt.timedelta(seconds=35)).isoformat()}
    api(9093, "/api/v2/alerts", [alert])
    print("Submitted", label, "to Alertmanager. Check Telegram for FIRING and RESOLVED within 2 minutes.")


if __name__ == "__main__":
    {"check": check, "pair": pair, "test": test}[sys.argv[1]]()
