# SecureFlow | Patching an Alpine-based Nginx image

On 22 December 2026, Trivy reported the same nine HIGH findings in the original and hardened images. After the package upgrade, the patched archive returned zero HIGH or CRITICAL findings. The website still passed all four smoke checks.

## Scan results

Trivy 0.77.0 scanned 72 Alpine 3.24.4 packages per image with the vulnerability scanner and a HIGH,CRITICAL filter.

| Image tag | BusyBox revision | HIGH | CRITICAL | Distinct CVEs |
| --- | --- | ---: | ---: | ---: |
| v2.1 | 1.37.0-r31 | 9 | 0 | 3 |
| v2.1-hardened | 1.37.0-r31 | 9 | 0 | 3 |
| v2.1-patched | 1.37.0-r35 | 0 | 0 | 0 |

The nine rows represent three identifiers repeated across busybox, busybox-binsh and ssl_client. The original reports listed CVE-2026-124747, CVE-2026-140044 and CVE-2026-38754. The scanner warned that some ratings came from other vendors.

The [runtime hardening exercise](../hardening/README.md) changed process privileges and filesystem access. The [patched Dockerfile](../../website/Dockerfile.patched) upgraded the packages before switching to the nginx user. The base image pull reported that nginx:alpine was already up to date. The package upgrade changed all three installed revisions from r31 to r35.

## Regression checks

The [patched Compose project](../../compose.patched.yaml) retains the service name `hardened`. It publishes port 8087 on the Ubuntu loopback interface.

| Check | Observed result |
| --- | --- |
| Nginx configuration | Syntax test passed |
| HTTP and content | HTTP 200, SecureFlow, version 2.1, one heading, exit 0 |
| Container identity | nginx, UID and GID 101 |
| PID 1 | CapEff 0000000000000000, NoNewPrivs 1 |
| Response headers | nosniff, DENY, no-referrer and a Content Security Policy |
| Patched Trivy scan with --exit-code 1 | Exit 0 |

## Repeat the patched deployment

From the repository root on Ubuntu with Docker Compose, Bash and curl, run the following commands.

```bash
sudo docker build --pull --no-cache -f website/Dockerfile.patched -t secureflow-web:v2.1-patched website
sudo docker run --rm secureflow-web:v2.1-patched -t
sudo docker run --rm --entrypoint apk secureflow-web:v2.1-patched list --installed | grep -E '^(busybox|ssl_client)-'
sudo docker compose -f compose.patched.yaml up -d --wait --wait-timeout 60
./scripts/smoke-test.sh 8087
sudo docker compose -f compose.patched.yaml exec hardened id
sudo docker compose -f compose.patched.yaml exec hardened grep -E 'CapEff|NoNewPrivs' /proc/1/status
curl -I http://127.0.0.1:8087/
```

## Compare local reports

With all three image tags available, use a new temporary directory for archives. Keep historical JSON exports separate before repeating this lab. The commands below write new JSON files under docs/security.

```bash
(
  set -eu
  scans=$(mktemp -d)
  mkdir -p "$HOME/.cache/trivy" docs/security
  for name in original hardened patched; do
    tag=v2.1
    if [ "$name" != original ]; then tag="v2.1-$name"; fi
    sudo docker save -o "$scans/$name.tar" "secureflow-web:$tag"
    sudo docker run --rm -v "$HOME/.cache/trivy:/root/.cache/trivy" \
      -v "$scans:/scans:ro" aquasec/trivy:0.77.0 image \
      --input "/scans/$name.tar" --scanners vuln --severity HIGH,CRITICAL \
      --format json > "docs/security/$name.json.tmp"
    mv "docs/security/$name.json.tmp" "docs/security/$name.json"
  done
  echo "Archives retained in $scans"
)
python3 scripts/compare-scans.py
```

The [comparison script](../../scripts/compare-scans.py) checks the package, installed revision, CVE and severity of each finding against the recorded run. Exit 0 means a match, 1 means review changed results, and 2 means missing or invalid input. A changed baseline may reflect a newer image or advisory database. A zero result covers only the selected severities in this scan. The scan does not establish exploitability or test the application for other security issues.
