# SecureFlow dashboard

Run from the repository root on the Ubuntu VM with the monitoring branch
merged. The existing patched service on port 8087 must be available.
Run as the normal Ubuntu user. The script requests sudo for Docker only.

    bash scripts/grafana.sh up
    bash scripts/grafana.sh password

Open http://127.0.0.1:3000/d/secureflow-overview in the Ubuntu VM and sign
in as admin using the second command's output. Keep that output private.
The generated password and Grafana database stay in
~/.local/share/secureflow-grafana outside Git. The password is a bootstrap
credential. If you change it via the UI, update the local password file
privately as well for the verification command.

The dashboard is provisioned from monitoring/grafana/dashboards/overview.json.
Eight panels refresh every 30 seconds. The default window is one hour in
browser time. Select a wider window to see earlier samples still retained by
Prometheus. The application panel tracks the Blackbox result. A green scrape
does not prove that the site passed the probe. CPU is a one-minute rate and
memory is the cgroup charge including cache. No Docker health-state metric
is collected. Check secureflow_container_read_ok in Prometheus for missing
containers. Refresh container discovery after deploying a replacement with
bash scripts/monitoring.sh up.

    bash scripts/grafana.sh check
    bash scripts/grafana.sh logs
    bash scripts/grafana.sh down

The check requests live data through Grafana for the primary expression in
each panel. It verifies data presence, not the health of every service.
Down removes only Grafana. Run it before stopping the monitoring project
so Compose can remove the network. The local database persists.
