-- SakuPOS Anonymous Active-User Telemetry Schema (Cloudflare D1)
-- Run once in Cloudflare Dashboard -> Workers & Pages -> D1 -> Console (or `wrangler d1 execute`)

CREATE TABLE IF NOT EXISTS active_installs (
  install_id TEXT PRIMARY KEY,
  app_version TEXT NOT NULL,
  platform TEXT NOT NULL,
  device_type TEXT NOT NULL,
  first_seen_at TEXT NOT NULL,
  last_seen_at TEXT NOT NULL,
  last_seen_date TEXT NOT NULL,
  ping_count INTEGER NOT NULL DEFAULT 1
);

CREATE INDEX IF NOT EXISTS idx_active_installs_last_seen_date
  ON active_installs (last_seen_date);

CREATE TABLE IF NOT EXISTS daily_active_pings (
  day TEXT NOT NULL,
  install_id TEXT NOT NULL,
  platform TEXT NOT NULL,
  device_type TEXT NOT NULL,
  app_version TEXT NOT NULL,
  PRIMARY KEY (day, install_id)
);

CREATE INDEX IF NOT EXISTS idx_daily_active_pings_day
  ON daily_active_pings (day);
