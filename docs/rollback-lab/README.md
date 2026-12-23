# SecureFlow automated rollback lab

Run in the repository root on Ubuntu with sudo Docker, Bash, curl and flock.
The existing smoke test expects application version 2.1, including in the local
v2.2-iac image. The lab uses a dedicated container on 127.0.0.1:8091.
Only deploy trusted local images designed for nginx on port 8080.

    bash scripts/rollback-lab.sh init secureflow-web:v2.2-iac
    bash scripts/test-rollback.sh
    bash scripts/rollback-lab.sh status

The test builds two local images from the baseline and temporary HTML.
The wrong version still contains SecureFlow, so health passes and the
version check rejects it. The maintenance page fails the health probe.
Both tests require the original container and image IDs after recovery.
Expected final line is PASS: BOTH ROLLBACK TESTS. Run the tests before
deploying another baseline. No images are pushed.

For an optional successful replacement with another known local build:

    bash scripts/rollback-lab.sh deploy secureflow-web:v2.1-patched

The script validates and retains the current container, resolves the candidate
to a local immutable image ID, stops the old container and starts the candidate.
It removes the previous container only after acceptance. This causes downtime.
The Docker health probe checks content. The separate smoke test checks HTTP
status, app identity, expected version and heading count.

Deploy returns 0 on success. A rejected release with verified recovery returns
1 and prints ROLLBACK VERIFIED. The test harness treats this specific outcome
as expected. Any other error needs investigation. Initial deployment has no
fallback. Power loss and VM freezes can interrupt the script. If interrupted,
inspect sudo docker ps -a --filter label=org.secureflow.rollback-lab=8091
before attempting recovery. Never remove the previous container until verified.
This is a local exercise with no production traffic, database migration, or CI trigger.

## Cleanup

    bash scripts/rollback-lab.sh down
    sudo docker image rm secureflow-lab-8091:wrong-version secureflow-lab-8091:unhealthy

Cleanup only targets the lab container and two fixture tags.
