# SecureFlow | Continuous integration

A push to [7fae729](https://github.com/Sathursha29/SecureFlow/commit/7fae729) on main triggered the [GitHub Actions workflow](../../.github/workflows/secureflow-ci.yml). The run finished in 45 seconds. Its verification job took 40 seconds.

![Successful run and downloadable Trivy report](run.webp)

## What the job verified

1. The runner validated the patched Compose file, built the image and exported it for Trivy.
2. Trivy scanned the archive for HIGH and CRITICAL vulnerabilities. A matching finding makes the scanner return exit code 10. The workflow attempts to retain the JSON report even when this step fails.
3. After the scan passed, the runner tested the Nginx configuration and started the patched Compose service. It waited for health and checked that the running image matched the image built by the job.
4. All four smoke checks and nine runtime checks passed. The cleanup step removed the temporary deployment.

![Verification steps and timings](job.webp)

The smoke test checked HTTP 200, the application name, the expected version and a single heading. Runtime checks covered health, a read-only root filesystem, privileged mode disabled, memory, CPU and PID limits, a non-root master, zero effective capabilities and no new privileges.

![Four smoke checks and nine runtime checks](checks.webp)

## Scan evidence

The [report summary](scan-summary.json) records selected fields from the downloaded secureflow-trivy artifact. The workflow supplies the severity filter. The screenshots identify the run and commit. The report identifies the scanned image.

| Measure | Observed |
| --- | --- |
| Image | secureflow-web:v2.1-patched |
| OS packages | 72 on Alpine 3.24.4 |
| Trivy | 0.77.0 |
| HIGH / CRITICAL findings | 0 / 0 |
| busybox, busybox-binsh, ssl_client | 1.37.0-r35 each |

This result applies to the scanned build and severity filter. It does not cover lower severities, secrets or a production deployment. See the [local remediation comparison](../security/README.md) for the earlier image results.

To check the downloaded report against the recorded digest, run this command from the directory containing the original ZIP and compare the result with the summary.

```bash
unzip -p secureflow-trivy.zip trivy.json | sha256sum
```

## Next exercise · verify the failure path

On a test branch, change only the visible version in website/index.html from 2.1 to 9.9. Open a pull request targeting main. Confirm that the smoke test reaches the version assertion and reports an incorrect version. Revert the test commit on that branch, push again and check for a green run. A build or scanner failure alone does not demonstrate that the version assertion works.
