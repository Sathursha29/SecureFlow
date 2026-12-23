# SecureFlow validation record

[Project overview](../../README.md) · [Alert rules](../../monitoring/alerts/rules.yml) · [Rule tests](../../monitoring/alerts/tests.yml)

## Incident drill · 23 December 2026

The operator paused `secureflow-patched-hardened-1` for 90 seconds. The test script resumed it at the end of the pause. Prometheus and Alertmanager detected the change and reported recovery. The rollback lab was separate.

| Sri Lanka time | Observation |
| --- | --- |
| 22:50 | Telegram received a FIRING message for SecureFlowDown. Prometheus showed one firing rule and four inactive rules. |
| 22:51 | Telegram received RESOLVED for the same alert. The message body retained the original rule description. |
| After recovery | Grafana showed UP, HTTP 200 and four scrape targets. Fresh monitoring checks and all four smoke checks passed. |

The Telegram timestamps show message receipt to the minute. They cannot establish exact detection or recovery latency.

### Notification pair

| Incident opened | Incident cleared |
| --- | --- |
| ![Telegram FIRING notification at 22:50](firing.webp) | ![Telegram RESOLVED notification at 22:51](resolved.webp) |

### Rule evaluation

![Prometheus showing SecureFlowDown firing and four other rules inactive](prometheus.webp)

### Why availability still read 70% after recovery

![Grafana after recovery with current status UP and HTTP 200 while five-minute availability reads 70 percent](recovery.webp)

The status tile shows the latest probe. The availability panel averages successful and failed probe samples from the preceding five minutes. At a 15-second interval, six failures among twenty samples would produce 70%. The screenshot is consistent with the planned pause. It does not measure exact downtime.

```promql
avg_over_time(probe_success{job="secureflow"}[5m]) * 100
```

## Interpreting the signals

| Signal | Interpretation |
| --- | --- |
| `up{job="secureflow"}` | Prometheus successfully scraped the exporter for this probe. |
| `probe_success{job="secureflow"}` | The application passed the HTTP and content checks. |
| `secureflow_container_read_ok` | The exporter could read the container's cgroup data. |

The CPU warning uses a two-minute rate above 0.40 CPU cores sustained for two minutes. Memory uses an absolute 100 MiB threshold sustained for two minutes. These thresholds apply independently of each container's quota. The CPU and memory tests used simulated series. The live outage exercised the application rule.

## Verification without an outage

Run from the repository root with the monitoring stack active.

```bash
bash scripts/alerts.sh check &&
bash scripts/grafana.sh check
```

With Telegram paired, `bash scripts/alerts.sh test` sends an expiring synthetic alert directly to Alertmanager. This checks delivery without exercising the HTTP rule. The screenshots above show the separate live probe incident.

## Rollback evidence

The isolated test on port 8091 used two candidates. The version 9.9 page contained SecureFlow and passed the container health probe. The smoke test rejected it. The maintenance page failed the health probe. The [test harness](../../scripts/test-rollback.sh) compared the container and image IDs before and after each attempt. Both comparisons passed.

The alerts report changes in availability. Only the deployment script performs rollback during a candidate deployment.
