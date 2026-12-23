# Infrastructure as Code Security Scanning

## Objective

Detect Dockerfile security misconfigurations before image builds.

## Tools

- Trivy 0.77.0
- Docker Engine
- Bash
- GitHub Actions

## Security Findings

| Dockerfile | HIGH | LOW | Total |
|---|---:|---:|---:|
| Original | 1 | 1 | 2 |
| Hardened | 0 | 1 | 1 |
| Patched before remediation | 0 | 1 | 1 |
| Patched after remediation | 0 | 0 | 0 |

## Remediation

### DS-0002 - Missing non-root user

Severity: HIGH

Configured USER nginx to run the application as a non-root user.

### DS-0026 - Missing HEALTHCHECK

Severity: LOW

Implemented an image-level health check.

- Interval: 10 seconds
- Timeout: 3 seconds
- Start period: 5 seconds
- Retries: 3
- Endpoint: http://127.0.0.1:8080/

## Runtime Validation

| Test | Result |
|---|---|
| Docker image build | PASS |
| Container health | PASS |
| HTTP status 200 | PASS |
| Application version | PASS |
| Smoke tests | PASS |

## Automated Security Testing

Run ./scripts/iac-scan.sh from the repository root.

| Test | Exit Code | Result |
|---|---:|---|
| Remediated Dockerfile | 0 | PASS |
| Original Dockerfile failure detection | 10 | PASS |

Failure detection was validated in an isolated temporary directory.

## CI Integration

The Trivy configuration scan runs after Gitleaks and before
the Docker image build.

All severity levels are included.

A failed scan prevents subsequent build and publishing steps.

## Scope

The automated scan targets website/Dockerfile.patched.
Previous Dockerfiles are retained as comparison baselines.
Docker Compose security validation is outside this scan's scope.
