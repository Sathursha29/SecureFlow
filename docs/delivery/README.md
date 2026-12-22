# SecureFlow | Deploy a GHCR preview

The [workflow](../../.github/workflows/secureflow-ci.yml) publishes an image after verification on main. The Ubuntu deployment is operator-triggered. The first publication returned an unknown blob error. Retrying the failed job succeeded without a code change. The underlying cause was not established.

## Baseline observed on 22 December 2026

The container named `secureflow-ghcr` served the following image on Ubuntu loopback port 8088.

```text
ghcr.io/sathursha29/secureflow-web:sha-1d50eddc4578aa787b758935506f9644b67a37e5
```

Docker reported healthy. The page returned HTTP 200 and passed all four smoke checks. The container user was nginx (UID 101). PID 1 showed zero effective capabilities and NoNewPrivs set to 1.

## Repeat the deployment

Run from the SecureFlow repository root on Ubuntu with Docker Compose v2, Bash, sudo and curl. Reserve local port 8089 and the Compose project name secureflow-preview for this lab.

```bash
bash scripts/deploy-ghcr.sh
```

The [script](../../scripts/deploy-ghcr.sh) looks up the source container's image ID and selects its GHCR repository digest. It pulls by digest, checks the image ID, starts the separate [preview](../../compose.ghcr.yaml), waits for health, compares the preview image ID and runs the existing smoke test. The original container remains on port 8088. Repeating the command manages the same preview project.

For a fresh VM without the source container, pass the full trusted repository digest printed by the first run as the only argument. A commit-based tag and a registry digest identify different objects. Compare the registry digest with the successful publishing log if you need to verify the source.

A failed preview stays available for investigation. There is no automatic rollback. Remove only the preview with:

```bash
bash scripts/deploy-ghcr.sh down
```
