# Automated Rollback Validation Results

## Test environment

- Platform: Ubuntu 24.04.3 LTS
- Runtime: Docker Engine
- Application: SecureFlow Version 2.1
- Testing port: 8091
- Baseline image: secureflow-web:v2.2-iac
- Test date: 2026-12-23

## Scenario 1 - Incorrect application version

The candidate passed its container health check and returned
HTTP 200. The application smoke test detected the incorrect
version and triggered automatic rollback.

Result: PASS

## Scenario 2 - Unhealthy application

The candidate failed its container health check.
The deployment script automatically restored the previous
working container.

Result: PASS

## Recovery evidence

| Property | Before | After |
|---|---|---|
| Container ID | 8b2a9f855fca | 8b2a9f855fca |
| Image ID | ab5135681011 | ab5135681011 |
| Application version | 2.1 | 2.1 |
| Health | Healthy | Healthy |
| HTTP status | 200 | 200 |

## Final result

Both automated rollback scenarios passed.
The test suite returned exit code 0.

## Limitations

- Single-port deployment introduces temporary downtime.
- Recovery depends on the previous container remaining available.
- Database rollback and host failure recovery are outside scope.
