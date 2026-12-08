/**
 * SakuPOS Free Issue Relay & Anonymous Active-User Counter (Cloudflare Workers)
 *
 * Routes:
 *   - POST / or POST /issue : Creates GitHub Issues in `harismuda/sakupos`
 *   - POST /ping            : Records anonymous daily active-install ping in Cloudflare D1
 *   - GET  /stats?key=...   : Private founder dashboard (HTML or `?format=json`) showing
 *                             Total Installs, DAU, WAU, MAU, Platform, Device & Version counts.
 *
 * Required Cloudflare Worker Bindings / Secrets:
 *   - Secret  `GITHUB_TOKEN` : Fine-Grained PAT with ONLY `Issues: Read and write` on `harismuda/sakupos`
 *   - Secret  `STATS_KEY`    : Random secret string you choose to view `/stats`
 *   - D1 DB   `DB`           : Cloudflare D1 database initialized with `cloudflare-worker/schema.sql`
 * Optional Variable:
 *   - Var     `GITHUB_REPO`  : defaults to `harismuda/sakupos`
 */

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
};

function jsonResponse(payload, status = 200) {
  return new Response(JSON.stringify(payload), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...CORS_HEADERS,
    },
  });
}

function htmlResponse(html, status = 200) {
  return new Response(html, {
    status,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

/** Returns YYYY-MM-DD in WIB (UTC+7) so Indonesian daily stats align with local store hours. */
function getWibDateString(date = new Date()) {
  const wibMs = date.getTime() + 7 * 60 * 60 * 1000;
  return new Date(wibMs).toISOString().slice(0, 10);
}

function getWibDateDaysAgo(daysAgo) {
  const d = new Date(Date.now() - daysAgo * 24 * 60 * 60 * 1000);
  return getWibDateString(d);
}

function timingSafeEqual(a, b) {
  if (typeof a !== "string" || typeof b !== "string") return false;
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function escapeHtml(str) {
  return String(str)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

async function handleUsagePing(request, env) {
  let data;
  try {
    data = await request.json();
  } catch {
    return jsonResponse({ ok: false, error: "Payload JSON tidak valid." }, 400);
  }

  const installId = String(data.installId || "").trim();
  if (!/^[a-zA-Z0-9_-]{8,64}$/.test(installId)) {
    return jsonResponse({ ok: false, error: "installId tidak valid." }, 400);
  }

  const allowedPlatforms = new Set([
    "android",
    "windows",
    "web",
    "ios",
    "macos",
    "linux",
    "unknown",
  ]);
  const allowedDeviceTypes = new Set(["phone", "tablet", "desktop", "unknown"]);

  const rawPlatform = String(data.platform || "unknown").trim().toLowerCase();
  const rawDeviceType = String(data.deviceType || "unknown").trim().toLowerCase();
  const platform = allowedPlatforms.has(rawPlatform) ? rawPlatform : "unknown";
  const deviceType = allowedDeviceTypes.has(rawDeviceType)
    ? rawDeviceType
    : "unknown";
  const appVersion = String(data.appVersion || "unknown")
    .trim()
    .replace(/[^a-zA-Z0-9._+-]/g, "")
    .slice(0, 30) || "unknown";

  // Graceful no-op if D1 binding is not attached yet so the app never errors.
  if (!env.DB) {
    return jsonResponse({ ok: true, stored: false });
  }

  const nowIso = new Date().toISOString();
  const todayWib = getWibDateString();

  await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO active_installs (
         install_id, app_version, platform, device_type,
         first_seen_at, last_seen_at, last_seen_date, ping_count
       ) VALUES (?1, ?2, ?3, ?4, ?5, ?5, ?6, 1)
       ON CONFLICT(install_id) DO UPDATE SET
         app_version = excluded.app_version,
         platform = excluded.platform,
         device_type = excluded.device_type,
         last_seen_at = excluded.last_seen_at,
         last_seen_date = excluded.last_seen_date,
         ping_count = active_installs.ping_count + 1`
    ).bind(installId, appVersion, platform, deviceType, nowIso, todayWib),
    env.DB.prepare(
      `INSERT OR REPLACE INTO daily_active_pings (
         day, install_id, platform, device_type, app_version
       ) VALUES (?1, ?2, ?3, ?4, ?5)`
    ).bind(todayWib, installId, platform, deviceType, appVersion),
  ]);

  return jsonResponse({ ok: true, stored: true, day: todayWib });
}

async function handleStats(request, env, url) {
  if (!env.STATS_KEY) {
    return jsonResponse(
      { ok: false, error: "Secret STATS_KEY belum dikonfigurasi di Cloudflare." },
      500
    );
  }

  const authHeader = request.headers.get("Authorization") || "";
  const bearerKey = authHeader.startsWith("Bearer ")
    ? authHeader.slice(7).trim()
    : "";
  const queryKey = (url.searchParams.get("key") || "").trim();
  const providedKey = bearerKey || queryKey;

  if (!providedKey || !timingSafeEqual(providedKey, env.STATS_KEY)) {
    return jsonResponse({ ok: false, error: "Unauthorized" }, 401);
  }

  if (!env.DB) {
    return jsonResponse(
      { ok: false, error: "Cloudflare D1 binding `DB` belum terpasang." },
      500
    );
  }

  const today = getWibDateString();
  const sevenDaysAgo = getWibDateDaysAgo(6);
  const thirtyDaysAgo = getWibDateDaysAgo(29);
  const fourteenDaysAgo = getWibDateDaysAgo(13);

  const [
    totalsRes,
    dauRes,
    wauRes,
    mauRes,
    platformRes,
    deviceRes,
    versionRes,
    dailyRes,
  ] = await env.DB.batch([
    env.DB.prepare("SELECT COUNT(*) AS count FROM active_installs"),
    env.DB.prepare(
      "SELECT COUNT(DISTINCT install_id) AS count FROM daily_active_pings WHERE day = ?1"
    ).bind(today),
    env.DB.prepare(
      "SELECT COUNT(DISTINCT install_id) AS count FROM daily_active_pings WHERE day >= ?1"
    ).bind(sevenDaysAgo),
    env.DB.prepare(
      "SELECT COUNT(DISTINCT install_id) AS count FROM daily_active_pings WHERE day >= ?1"
    ).bind(thirtyDaysAgo),
    env.DB.prepare(
      "SELECT platform, COUNT(*) AS count FROM active_installs GROUP BY platform ORDER BY count DESC"
    ),
    env.DB.prepare(
      "SELECT device_type, COUNT(*) AS count FROM active_installs GROUP BY device_type ORDER BY count DESC"
    ),
    env.DB.prepare(
      "SELECT app_version, COUNT(*) AS count FROM active_installs GROUP BY app_version ORDER BY count DESC LIMIT 10"
    ),
    env.DB.prepare(
      "SELECT day, COUNT(DISTINCT install_id) AS count FROM daily_active_pings WHERE day >= ?1 GROUP BY day ORDER BY day DESC"
    ).bind(fourteenDaysAgo),
  ]);

  const stats = {
    ok: true,
    generatedAtWib: `${today} (WIB)`,
    totalInstalls: totalsRes.results[0]?.count ?? 0,
    dau: dauRes.results[0]?.count ?? 0,
    wau: wauRes.results[0]?.count ?? 0,
    mau: mauRes.results[0]?.count ?? 0,
    byPlatform: platformRes.results || [],
    byDeviceType: deviceRes.results || [],
    byVersion: versionRes.results || [],
    recentDaily: dailyRes.results || [],
  };

  if (url.searchParams.get("format") === "json") {
    return jsonResponse(stats);
  }

  const renderRows = (rows, keyField) =>
    rows.length === 0
      ? `<tr><td colspan="2" class="muted">Belum ada data</td></tr>`
      : rows
          .map(
            (r) =>
              `<tr><td>${escapeHtml(r[keyField])}</td><td class="num">${escapeHtml(r.count)}</td></tr>`
          )
          .join("");

  const html = `<!doctype html>
<html lang="id">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>SakuPOS Active Users</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif; background: #faf8f5; color: #2b1d14; margin: 0; padding: 24px; }
    .wrap { max-width: 820px; margin: 0 auto; }
    h1 { margin: 0 0 4px; font-size: 22px; }
    .sub { color: #6e6055; font-size: 13px; margin-bottom: 20px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(160px, 1fr)); gap: 12px; margin-bottom: 20px; }
    .kpi { background: #fff; border: 1px solid #e7e1d8; border-radius: 12px; padding: 16px; }
    .kpi-label { font-size: 12px; color: #6e6055; margin-bottom: 6px; }
    .kpi-val { font-size: 28px; font-weight: 700; color: #2b1d14; font-variant-numeric: tabular-nums; }
    .kpi-val.accent { color: #c45d28; }
    .panels { display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 12px; }
    .card { background: #fff; border: 1px solid #e7e1d8; border-radius: 12px; padding: 16px; }
    .card h2 { font-size: 14px; margin: 0 0 10px; }
    table { width: 100%; border-collapse: collapse; font-size: 13px; }
    td { padding: 6px 0; border-bottom: 1px solid #f1ece4; }
    tr:last-child td { border-bottom: none; }
    td.num { text-align: right; font-weight: 600; font-variant-numeric: tabular-nums; }
    .muted { color: #8c7d70; }
  </style>
</head>
<body>
  <div class="wrap">
    <h1>SakuPOS - Statistik Pengguna Aktif</h1>
    <div class="sub">100% anonim (tanpa data transaksi) - Tanggal: ${escapeHtml(stats.generatedAtWib)}</div>
    <div class="grid">
      <div class="kpi"><div class="kpi-label">Total Install Unik</div><div class="kpi-val accent">${stats.totalInstalls}</div></div>
      <div class="kpi"><div class="kpi-label">Aktif Hari Ini (DAU)</div><div class="kpi-val">${stats.dau}</div></div>
      <div class="kpi"><div class="kpi-label">Aktif 7 Hari (WAU)</div><div class="kpi-val">${stats.wau}</div></div>
      <div class="kpi"><div class="kpi-label">Aktif 30 Hari (MAU)</div><div class="kpi-val">${stats.mau}</div></div>
    </div>
    <div class="panels">
      <div class="card"><h2>Perangkat</h2><table>${renderRows(stats.byDeviceType, "device_type")}</table></div>
      <div class="card"><h2>Platform</h2><table>${renderRows(stats.byPlatform, "platform")}</table></div>
      <div class="card"><h2>Versi Aplikasi</h2><table>${renderRows(stats.byVersion, "app_version")}</table></div>
      <div class="card"><h2>DAU 14 Hari Terakhir</h2><table>${renderRows(stats.recentDaily, "day")}</table></div>
    </div>
  </div>
</body>
</html>`;

  return htmlResponse(html);
}

async function handleIssueRelay(request, env) {
  if (!env.GITHUB_TOKEN) {
    return jsonResponse(
      { ok: false, error: "Server GITHUB_TOKEN belum dikonfigurasi." },
      500
    );
  }

  let data;
  try {
    data = await request.json();
  } catch {
    return jsonResponse({ ok: false, error: "Payload JSON tidak valid." }, 400);
  }

  const type = data.type === "feature" ? "feature" : "bug";
  const title = String(data.title || "").trim();
  const description = String(data.description || "").trim();
  const contact = String(data.contact || "").trim().slice(0, 120);
  const appVersion = String(data.appVersion || "unknown").trim().slice(0, 30);
  const platform = String(data.platform || "unknown").trim().slice(0, 40);
  const screenSize = String(data.screenSize || "unknown").trim().slice(0, 30);
  const logs = String(data.logs || "").trim().slice(0, 2000);

  if (title.length < 3 || title.length > 120) {
    return jsonResponse(
      { ok: false, error: "Judul laporan harus 3 sampai 120 karakter." },
      400
    );
  }
  if (description.length < 5 || description.length > 3000) {
    return jsonResponse(
      { ok: false, error: "Deskripsi laporan harus 5 sampai 3000 karakter." },
      400
    );
  }

  const prefix = type === "feature" ? "[Feature]" : "[Bug]";
  const label = type === "feature" ? "enhancement" : "bug";
  const issueTitle = `${prefix}: ${title}`;

  const lines = [
    type === "feature"
      ? "### Usulan Fitur (Dari Aplikasi SakuPOS)"
      : "### Laporan Bug (Dari Aplikasi SakuPOS)",
    description,
    "",
    "### Info Perangkat",
    `- **Versi SakuPOS:** v${appVersion}`,
    `- **Platform:** ${platform}`,
    `- **Resolusi Layar:** ${screenSize}`,
  ];

  if (contact) {
    const safeReporter = contact.replace(
      /(\+62|62|0)8[0-9\-\s]{7,13}/g,
      "[disembunyikan]"
    );
    lines.push(`- **Pelapor:** ${safeReporter}`);
  }

  if (type === "bug" && logs) {
    lines.push("", "### Log Error Lokal Terakhir", "```text", logs, "```");
  }

  const repo = env.GITHUB_REPO || "harismuda/sakupos";
  const ghResp = await fetch(`https://api.github.com/repos/${repo}/issues`, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${env.GITHUB_TOKEN}`,
      Accept: "application/vnd.github+json",
      "User-Agent": "SakuPOS-Issue-Relay",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      title: issueTitle,
      body: lines.join("\n"),
      labels: [label],
    }),
  });

  if (!ghResp.ok) {
    const errText = await ghResp.text();
    return jsonResponse(
      {
        ok: false,
        error: `GitHub API error (${ghResp.status})`,
        detail: errText.slice(0, 300),
      },
      502
    );
  }

  const created = await ghResp.json();
  return jsonResponse({
    ok: true,
    issueNumber: created.number,
    issueUrl: created.html_url,
  });
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";

    if (request.method === "GET" && path === "/stats") {
      return handleStats(request, env, url);
    }

    if (request.method === "POST" && path === "/ping") {
      return handleUsagePing(request, env);
    }

    if (request.method === "POST" && (path === "/" || path === "/issue")) {
      return handleIssueRelay(request, env);
    }

    return jsonResponse({ ok: false, error: "Not found" }, 404);
  },
};
