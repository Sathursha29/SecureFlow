#!/usr/bin/env bash
# Dedicated local, single-port lab. Never manage the existing Compose projects.
set -euo pipefail
cd "$(dirname "$0")/.."
name=secureflow-lab-8091
label=org.secureflow.rollback-lab=8091
d=(sudo docker)
smoke() { bash scripts/smoke-test.sh 8091; }
die() { echo "ERROR: $*" >&2; exit 2; }
[[ -r scripts/smoke-test.sh ]] || die "Missing smoke-test.sh"
exec 9<"$0"
flock -n 9 || die "Another rollout is running"
sudo -v
rows=$("${d[@]}" ps -a --no-trunc --filter "label=$label" --format '{{.Names}} {{.ID}}')
old=$(awk -v n="$name" '$1==n{print $2}' <<<"$rows")
left=$(awk -v n="$name" '$1!=n{print $1}' <<<"$rows")
[[ -z $left ]] || die "Interrupted lab detected. Inspect before continuing: $left"

check() {
    local cid=$1 expected=$2 state
    for ((i=0;i<30;i++)); do
        state=$("${d[@]}" inspect -f '{{.Image}} {{.State.Status}} {{.State.Health.Status}}' "$cid") || return 1
        case "$state" in
            "$expected running healthy") echo "HEALTH PASS $expected"; smoke || return 11; return 0 ;;
            "$expected running starting") sleep 1 ;;
            *) echo "HEALTH FAIL $state"; return 10 ;;
        esac
    done
    echo "HEALTH FAIL timeout"
    return 10
}

case ${1:-} in
    down)
        if [[ -n $old ]]; then "${d[@]}" rm -f "$old"; fi
        exit 0 ;;
    init) [[ -z $old ]] || die "Lab exists. Run status instead." ;;
    deploy|status) [[ -n $old ]] || die "Run init first" ;;
    *) die "Usage: $0 init IMAGE | deploy IMAGE | status | down" ;;
esac
if [[ -n $old ]]; then
    previous=$("${d[@]}" inspect -f '{{.Image}}' "$old")
    echo "Previous image: $previous"
    check "$old" "$previous" || die "Baseline is not healthy. No deployment attempted."
    if [[ $1 == status ]]; then exit 0; fi
fi
[[ $# == 2 && $2 != -* ]] || die "Provide a local image"
image=$("${d[@]}" image inspect -f '{{.Id}}' "$2") || die "Image missing"
[[ $image =~ ^sha256:[0-9a-f]{64}$ ]] || die "Invalid image ID"
echo "Candidate image: $image"
candidate=''
recover() {
    trap - EXIT INT TERM
    if [[ -n $candidate ]]; then
        "${d[@]}" rm -f "$candidate" || die "Could not release lab port"
    fi
    [[ -n $old ]] || die "Initial deployment failed. No baseline exists."
    echo "Restoring $previous"
    if [[ $("${d[@]}" inspect -f '{{.Name}}' "$old") != "/$name" ]]; then
        "${d[@]}" rename "$old" "$name" || die "Restore name failed for $old"
    fi
    "${d[@]}" start "$old" || die "Could not restart $old"
    check "$old" "$previous" || die "Recovery failed. Inspect $old"
    echo "ROLLBACK VERIFIED $previous"
    exit 1
}
trap recover EXIT
trap 'exit 130' INT TERM
if [[ -n $old ]]; then
    "${d[@]}" rename "$old" "$name-previous"
    "${d[@]}" stop "$old"
fi
candidate=$("${d[@]}" create --pull=never --name "$name" --label "$label" \
    -p 127.0.0.1:8091:8080 --user nginx --read-only \
    --tmpfs /tmp:size=16m,mode=1777,noexec,nosuid,nodev \
    --cap-drop ALL --security-opt no-new-privileges:true \
    --memory 128m --cpus 0.5 --pids-limit 100 \
    --health-cmd='wget -qO- http://127.0.0.1:8080/ | grep -q SecureFlow' \
    --health-interval=3s --health-timeout=2s --health-retries=3 "$image")
"${d[@]}" start "$candidate"
check "$candidate" "$image"
trap - EXIT INT TERM
if [[ -n $old ]]; then "${d[@]}" rm "$old"; fi
echo "DEPLOY VERIFIED $image"
