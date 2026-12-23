# SecureFlow

**A DevSecOps lab for testing an Nginx release before and after deployment.** GitHub Actions checks each change and publishes verified images to GitHub Container Registry (GHCR) on `main`. On an Ubuntu VM, a local deployment script rejects bad releases and restores the previous container. Prometheus probes the running application and Alertmanager sends incident and recovery messages to Telegram.

[Run the lab](#run-the-lab) · [Architecture](#architecture) · [Outage evidence](docs/validation/README.md) · [CI workflow](.github/workflows/secureflow-ci.yml)

![Grafana service overview showing HTTP 200, four scrape targets, probe latency and container resources](docs/validation/dashboard.webp)

## What the tests showed

| Experiment | Observed result | Reproduce or inspect |
| --- | --- | --- |
| Patch the Nginx image | Trivy reported nine HIGH package findings across three CVEs before patching and zero HIGH or CRITICAL findings on the patched build. | [Scan comparison](docs/security/README.md) |
| Run with fewer privileges | Nginx ran as UID 101 with zero effective capabilities, a read-only root filesystem and no new privileges. | [Compose settings](compose.patched.yaml) |
| Deploy two faulty candidates | A wrong version passed health checks but failed the smoke test. An unhealthy candidate failed earlier. Both tests restored the original container and image IDs. | [Rollback tests](scripts/test-rollback.sh) |
| Pause the monitored container for 90 seconds | The HTTP probe failed, Telegram reported the incident and recovery, and the five-minute probe success rate dipped to 70%. | [Incident timeline](docs/validation/README.md) |

Scan counts describe a specific build and severity filter. A fresh build can produce different results as packages and vulnerability data change.

## Architecture

```mermaid
flowchart TB
    subgraph ci["GitHub Actions"]
        change["Pull request or push to main"] --> gate["Gitleaks and Trivy config checks"]
        gate --> build["Build and scan patched image"]
        build --> verify["Health, smoke and runtime checks"]
        verify -->|Verified main build| registry["GHCR"]
    end
    subgraph vm["Ubuntu VM"]
        registry -->|Operator starts preview| preview["Digest-pinned preview · 8089"]
        local["Local Docker images"] --> app["Patched Nginx · 8087"]
        local --> lab["Rollback lab · 8091"]
        lab --> decision{"Candidate passes?"}
        decision -->|Yes| keep["Keep candidate"]
        decision -->|No| restore["Restore and verify previous container"]
        app -->|HTTP response| probe["Blackbox Exporter"]
        cgroup["Container cgroups"] --> exporter["Resource exporter"]
        probe -->|Probe metrics| prom["Prometheus · 9090"]
        exporter -->|CPU and memory| prom
        prom -->|Query results| graf["Grafana · 3000"]
        prom -->|Alerts| am["Alertmanager · 9093"]
    end
    am -->|Optional| tg["Telegram"]
```

The diagram follows artifacts and monitoring data. Prometheus initiates scrapes. Blackbox probes the application over Docker networking on port 8080. The host smoke test checks the loopback mapping on port 8087. Publishing an image leaves the VM unchanged until an operator deploys it.

## Run the lab

Use Ubuntu with Docker Engine, Compose v2, cgroup v2, Bash, Git, Python 3, curl and sudo access. Run these commands as a regular user on a fresh lab VM. If you already have a clone, start in its root directory and skip the clone step.

```bash
git clone https://github.com/Sathursha29/SecureFlow.git
cd SecureFlow
```

### 1. Build and check the patched application

```bash
sudo docker build -f website/Dockerfile.patched -t secureflow-web:v2.1-patched website &&
sudo docker compose -f compose.patched.yaml up -d --wait --wait-timeout 90 &&
bash scripts/smoke-test.sh 8087
```

Open [SecureFlow](http://127.0.0.1:8087/) in the VM. The smoke test expects HTTP 200, the application name, version 2.1 and exactly one heading.

### 2. Start monitoring and local alerts

```bash
bash scripts/monitoring.sh up &&
bash scripts/grafana.sh up &&
bash scripts/alerts.sh up
```

| Local page | What to check |
| --- | --- |
| [Prometheus targets](http://127.0.0.1:9090/targets) | Four scrape jobs report UP. Check the HTTP probe separately. |
| [Grafana overview](http://127.0.0.1:3000/d/secureflow-overview) | Sign in as admin. Run `bash scripts/grafana.sh password` privately for the initial password. |
| [Prometheus alerts](http://127.0.0.1:9090/alerts) | Five rules evaluate application availability, telemetry, CPU and memory. |
| [Alertmanager](http://127.0.0.1:9093/) | Inspect active alerts. An empty list is expected when all conditions are clear. |

Telegram is optional. Follow the [pairing guide](docs/alerts/README.md) to enable external messages. Keep bot credentials and Grafana passwords outside Git. The Compose overlays share a project. Avoid `--remove-orphans` because another overlay may own those containers.

### 3. Verify a running stack

```bash
bash scripts/alerts.sh check &&
bash scripts/grafana.sh check
```

These checks cover rule evaluation, Alertmanager registration, fresh samples, the website and dashboard queries. Check the [delivery evidence](docs/validation/README.md) for the separate Telegram test.

### 4. Stop the lab

```bash
bash scripts/alerts.sh down
bash scripts/grafana.sh down
bash scripts/monitoring.sh down
sudo docker compose -f compose.patched.yaml down
```

## Further exercises

- [Deploy a GHCR preview](docs/delivery/README.md) on port 8089 and verify its image digest.
- [Test automated rollback](docs/rollback-lab/README.md) on port 8091. The fixture tag `v2.2-iac` still serves application version 2.1.
- [Inspect the monitoring queries](docs/monitoring/README.md) and [Grafana provisioning](docs/grafana/README.md).

## Operational limits

This single-VM lab uses loopback ports and local storage. A VM outage can stop the application and its monitoring together. Detecting that failure requires a probe outside the VM. Rollback briefly interrupts service and covers container replacement only. Database migrations and production traffic switching are outside the exercise.
