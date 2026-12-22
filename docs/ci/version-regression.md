# How a healthy deployment failed the version check

[Pull request #1](https://github.com/Sathursha29/SecureFlow/pull/1) tested whether the [smoke test](../../scripts/smoke-test.sh) could catch the wrong release even when Nginx returned HTTP 200.

| Run | Expected version | Page version | Result |
| --- | --- | --- | --- |
| Intentional mismatch | 2.1 | 9.9 | Failed in 40 seconds |
| Correction on the same branch | 2.1 | 2.1 | Passed in 47 seconds |

## Failure

[Commit 29994b9](https://github.com/Sathursha29/SecureFlow/commit/29994b9) changed the title and visible version in the HTML. The Docker build, Trivy scan and health check passed. The server responded and the page contained SecureFlow. The smoke test then printed `FAIL: Incorrect version` and exited with code 1.

The job stopped before the heading assertion and nine runtime checks. Cleanup still ran.

![GitHub Actions log showing HTTP 200 followed by a failed version assertion](version-failure.webp)

## Recovery

The next commit restored version 2.1 on the same branch and kept the test expectations intact. GitHub reported a successful verify check for the pull request.

![Pull request checks passing in 47 seconds after the fix](version-recovery.webp)

## What the experiment established

The health probe checks whether the application responds with recognizable content. The version assertion independently checks which release is being served. A failed check demonstrates detection. Enforcing a merge restriction requires a separate repository rule.

[Return to the CI overview](README.md)
