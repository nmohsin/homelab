---
paths:
  - "modules/monitoring.nix"
---

# Monitoring gotchas

- Exporter ports (node_exporter 9100, exportarr 9707-9711, cAdvisor 9800) are localhost-only and need
  no firewall rules. Prometheus (9090) and Grafana (3030) are open on `tailscale0`.
- exportarr runs with `DynamicUser = true`, so sops secrets can't use `owner = "exportarr-*"`; use
  `mode = "0444"`.
- The Grafana datasource needs `jsonData.timeInterval = "60s"`, or short time ranges show "No data".
- Grafana dashboards and Uptime Kuma monitors are configured in their UIs, not Nix.
- Uptime Kuma uses `--network=host` and monitors via the Tailscale FQDN. Sonarr, Radarr and Prowlarr
  monitors use `/ping` (root returns non-200).
- Known issue: Grafana's `secret_key` is in plain text in this public repo. Moving it to sops means
  re-encrypting or re-entering any credentials Grafana stores.
