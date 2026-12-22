# SecureFlow | Nginx runtime hardening

The original v2.1 service ran its Nginx master as root and its workers as nginx. In the hardened deployment, the master and workers ran as nginx. Both services served the same release on separate loopback ports.

| Evidence | Current · 8084 | Hardened · 8086 |
| --- | --- | --- |
| Master process | root | nginx (UID 101) |
| Workers | nginx | nginx |
| Root filesystem | Writable by configuration | Write to the web directory rejected as read-only |
| Server header | nginx/1.31.11 | nginx |
| v2.1 smoke test | Passed | Passed |

## Reproduce the comparison

Use Ubuntu with Docker Compose v2, Bash and curl. From the repository root, start the [baseline Compose lab](../health/README.md) first. The hardened project uses a separate Compose file and network.

```bash
sudo docker build -f website/Dockerfile.hardened -t secureflow-web:v2.1-hardened website
sudo docker run --rm secureflow-web:v2.1-hardened -t
sudo docker compose -f compose.hardened.yaml up -d --wait --wait-timeout 60
bash scripts/check-hardening.sh
echo $?
./scripts/smoke-test.sh 8086
curl -I http://127.0.0.1:8086/
```

The [comparison script](../../scripts/check-hardening.sh) reads Docker configuration and PID 1 status. The baseline is for comparison. Only the hardened column is scored. Exit 0 means all nine targets matched, 1 means a mismatch, and 2 indicates missing evidence or a Docker error. UID 101 is specific to this image. If a rebuild changes that value, verify the new account before updating the target.

The resource targets are 128 MiB, 0.5 CPU and 100 PIDs. Docker inspection checks configuration. The drill did not measure enforcement under load.

## Evidence from the lab

### Service availability

All three containers reported healthy. The smoke test confirmed HTTP 200, SecureFlow content, version 2.1 and a single heading on port 8086.

![Compose services and passing smoke test](smoke.webp)

[View the rendered page](page.webp)

### Process privileges and HTTP headers

PID 1 reported zero effective capabilities and NoNewPrivs set to 1. The response included nosniff, DENY, no-referrer and a content security policy. The policy permits inline styles for the existing page. Moving styles to a separate file would allow a stricter style policy.

![HTTP response, nginx processes and PID 1 status](runtime.webp)

### Write protection

A test write to the web directory returned a read-only filesystem error. Nginx uses temporary storage under /tmp for runtime files.

![Rejected write to the Nginx document root](readonly.webp)
