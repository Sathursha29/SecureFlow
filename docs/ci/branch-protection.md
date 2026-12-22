# Required CI check on main

On 22 December 2026, I tested the required GitHub Actions check on the documentation pull request from `docs/ci-recovery` into `main`. The same pull request showed two different merge states.

## While verification ran

GitHub marked `SecureFlow CI / verify (pull_request)` as required. The merge button was disabled and its tooltip identified pending merge requirements.

![GitHub blocks merging while the required check runs](merge-pending.webp)

## After verification passed

The required job succeeded in 33 seconds. GitHub enabled the merge button.

![GitHub enables merging after the required check passes](merge-ready.webp)

## What this test covers

These captures show enforcement while the check was pending and eligibility to merge after it passed. They do not record a completed merge, a direct push attempt or a failing run under this rule.

The [earlier version regression exercise](version-regression.md) tested failure detection before this rule was configured. See the [workflow](../../.github/workflows/secureflow-ci.yml) for the checks inside the job.
