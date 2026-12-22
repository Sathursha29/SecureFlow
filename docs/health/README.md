# SecureFlow | Docker Compose health checks and recovery

I ran two Nginx releases side by side and removed the homepage from the older release by renaming it inside its container. Docker detected the failure while the container stayed up. I restored the file manually and verified HTTP 200 on port 8085.

| Observation | Current · v2.1 · 8084 | Previous · v1 · 8085 |
| --- | --- | --- |
| Before the drill | Healthy | Healthy |
| After the rename | Healthy | Running, unhealthy |
| After manual recovery | Healthy | Healthy, HTTP 200 |

## What the tests measure

The health check fetches the homepage inside each container on port 80 and looks for `SecureFlow`. Both releases can pass. The [smoke test](../../scripts/smoke-test.sh) also checks for version 2.1 and a single heading. On port 8085 it received HTTP 200 and rejected v1 with `FAIL: Incorrect version` and exit code 1.

The [Compose configuration](../../compose.yaml) schedules a check every 10 seconds with a 3-second timeout, a 5-second start period and three retries. The screenshots capture sample states. The wait times below are observation windows, not measured detection or recovery times.

## Reproduce locally

Use an Ubuntu shell with Git, Docker Engine, Compose v2 and curl. Start in the repository root with ports 8084 and 8085 free. On a fresh clone with full history, build both local tags first. Skip the builds if both images already exist.

```bash
git archive 56628e1:website | sudo docker build -t secureflow-web:v1 -
git archive 3a5f7c5:website | sudo docker build -t secureflow-web:v2.1 -
sudo docker compose config -q
sudo docker compose up -d --wait --wait-timeout 60
sudo docker compose ps
```

### 1. Establish the baseline

Confirm both services are healthy. The first command below tests service discovery over the Compose network. The next two check the published ports from Ubuntu.

```bash
sudo docker compose exec current wget -qO- http://previous | grep 'Version'
./scripts/smoke-test.sh 8084
./scripts/smoke-test.sh 8085
echo $?
```

![Both releases report healthy before the drill](before.webp)

### 2. Trigger and investigate the failure

Use only the disposable lab container with no host directory mounted over the Nginx document root. Leave the current service untouched.

```bash
sudo docker compose exec previous mv /usr/share/nginx/html/index.html /usr/share/nginx/html/index.backup
sleep 40
sudo docker compose ps
sudo docker compose logs --tail=10 previous
sudo docker inspect --format '{{json .State.Health}}' "$(sudo docker compose ps -q previous)" | python3 -m json.tool
sudo docker compose exec previous ls -l /usr/share/nginx/html/
```

![The previous container remains up but reports unhealthy](failure.webp)

The directory listing in the recovery capture shows the 796-byte file under the name `index.backup`. Nginx could no longer serve the expected homepage at the root URL. The process stayed up and the restart policy did not restore the page.

### 3. Restore the page and verify

```bash
sudo docker compose exec previous mv /usr/share/nginx/html/index.backup /usr/share/nginx/html/index.html
sleep 15
sudo docker compose ps
curl -I http://127.0.0.1:8085/
```

![Restored index.html, both services healthy and HTTP 200 with a 796-byte content length](recovery.webp)

The previous release is serving v1 again. Its version check should still fail when the expected release is v2.1.
