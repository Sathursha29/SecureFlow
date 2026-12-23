# SecureFlow availability monitoring

Run from the SecureFlow root with the patched application already
healthy on 127.0.0.1:8087 and container secureflow-patched-hardened-1.
Port 9090 must be free. Use a trusted local Docker network.

    bash scripts/monitoring.sh up
    bash scripts/monitoring.sh check
    bash scripts/monitoring.sh logs
    bash scripts/monitoring.sh down

Up checks the host page, finds the application's Docker network, validates
Compose and runs promtool. It recreates only the monitoring services.
If several networks are attached, set APP_NETWORK to the app network.
Down preserves metrics and leaves the application running. Run down before
removing the app network. Rerun up after a VM reboot.

Open http://127.0.0.1:9090/targets from the Ubuntu VM. Each of the four
jobs should be UP. Use the query page to check the actual result.

| Query | Expected |
|---|---|
| up{job="secureflow"} | 1 when the exporter returns metrics |
| probe_success{job="secureflow"} | 1 when the page meets the checks |
| probe_http_status_code{job="secureflow"} | 200 |
| probe_duration_seconds{job="secureflow"} | Current probe time in seconds |

The 15-second probe uses the internal address on port 8080. It needs
HTTP 200, SecureFlow and the expected version paragraph. Update the regex
and smoke test together for a release. The smoke test separately checks
the host mapping on 8087 at startup and when running check. It also checks
heading count. A missing probe series is not a successful check.

Prometheus is bound to host loopback. The exporter has no published port
and shares the application network. No Docker socket is mounted. The resources exporter reads Linux cgroup v2. Retention targets 24h
or 256MB of blocks. Allow additional disk space for writes and compaction.
Check usage with df -h / and sudo docker stats --no-stream.

## Container CPU and memory

Run `bash scripts/monitoring.sh up` to discover running SecureFlow web
containers and refresh their IDs after replacement. The exporter has no
published ports. It runs as UID 65534 with a read-only view of the VM's
cgroup hierarchy and reports only the selected container names. Use this
on a trusted single-user lab VM. It supports the standard Docker systemd
and cgroupfs paths on Linux cgroup v2. A mismatched ID or unreadable
group produces read_ok=0 and omits the unavailable measurements.

In Prometheus Graph, allow at least two scrapes for CPU. Each series
represents a container. 100% equals one full virtual CPU.

```promql
100 * rate(secureflow_container_cpu_seconds_total[1m])
```

Current memory in MiB includes charged cache, so values can differ from
the Docker CLI's working memory display.

```promql
secureflow_container_memory_bytes / 1024 / 1024
```

Check coverage with `secureflow_container_read_ok` and exporter health
with `up{job="resources"}`. The lab discovers application containers only.
The exporter reads counters on demand every scrape.

## Availability exercise, 23 December 2026

The patched web container was paused for a planned 45 seconds. The shell
test resumed it. Blackbox recorded a failed probe followed by recovery.
The follow-up check returned HTTP 200 and the host smoke test passed.

![Probe result falling from one to zero and returning to one](probe-recovery.webp)

The five-minute rolling proportion of successful probes fell from 100% to
90% and later returned to 100%. The graph does not establish an exact
outage duration or the exact number of failed probes.

![Five-minute probe success percentage](availability.webp)
