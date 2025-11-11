# Logs Directory

This folder stores time-organized logs collected from the running Docker services by the `log-collector` service defined in `docker-compose.yml`.

## How it works

- The `log-collector` service runs a lightweight container with the Docker CLI.
- It mounts the Docker socket read-only and this `logs/` directory.
- It executes `collect_logs.sh`, which:
  1. Creates a subdirectory per day (e.g. `2025-11-11`).
  2. Every 5 minutes collects logs from the `db`, `odoo`, and `nginx` containers since midnight.
  3. Appends new logs, removes duplicates, and keeps a per-service log file: `db.log`, `odoo.log`, `nginx.log`.
  4. Builds a combined `all.log` file for quick searching.
  5. Writes operational events to `collector.log`.

## File naming

```
logs/
  YYYY-MM-DD/
    db.log          # Postgres logs (from container stdout)
    odoo.log        # Odoo application logs
    nginx.log       # Nginx access/error logs (stdout/stderr)
    all.log         # Combined chronological merge
    collector.log   # Actions and status from the collector script
```

## Adding more services

Edit `collect_logs.sh` and update the `CONTAINERS` variable:
```sh
CONTAINERS="db odoo nginx pgadmin portainer"
```
Restart the `log-collector` service:
```bash
docker compose restart log-collector
```

## Searching logs

Example: find errors in today's Odoo log:
```bash
grep -i error logs/$(date +%Y-%m-%d)/odoo.log | tail -50
```

## Rotating / cleanup

To remove logs older than 30 days:
```bash
find logs -maxdepth 1 -type d -name '20*' -mtime +30 -exec rm -rf {} +
```
(Consider turning this into a cron job on the host.)

## Disk usage

Check how much space logs consume:
```bash
du -sh logs
```

## Disabling the collector

Comment out or remove the `log-collector` service in `docker-compose.yml` and remove the `./logs` bind mount if not needed.

## Notes

- Duplication removal uses `sort -u`, which sorts lines lexicographically; timestamps ensure ordering remains mostly chronological. For strict ordering without dedupe, remove the `sort -u` step.
- This approach relies on container stdout/stderr; for more structured logs, configure services to write to files or use a centralized stack (ELK / Loki / etc.).
