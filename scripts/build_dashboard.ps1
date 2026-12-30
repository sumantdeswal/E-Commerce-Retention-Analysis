# Build self-contained interactive HTML dashboard from PostgreSQL CSV exports
$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot
$exportsDir = Join-Path $projectRoot "data\exports"
$dashDir = Join-Path $projectRoot "dashboard"
if (-not (Test-Path $dashDir)) { New-Item -ItemType Directory -Path $dashDir | Out-Null }

$cohortData   = Import-Csv (Join-Path $exportsDir "vw_cohort_retention.csv")
$segmentData  = Import-Csv (Join-Path $exportsDir "vw_segment_summary.csv")
$repeatData   = Import-Csv (Join-Path $exportsDir "vw_repeat_purchase_summary.csv")
$categoryData = Import-Csv (Join-Path $exportsDir "vw_category_retention.csv")
$stateData    = Import-Csv (Join-Path $exportsDir "vw_state_retention.csv")

# Delivery timeliness metrics verified from PostgreSQL (sql/05_analysis_queries.sql)
$deliveryStats = @(
    @{ label = "On-Time Delivery"; customers = 85753; avg_review = 4.29; repeat_customers = 2609; repeat_rate = 3.04 },
    @{ label = "Late Delivery";    customers = 7605;  avg_review = 2.56; repeat_customers = 192;  repeat_rate = 2.52 }
)

$payload = @{
    cohort   = $cohortData
    segments = $segmentData
    repeat   = $repeatData[0]
    category = $categoryData
    state    = $stateData
    delivery = $deliveryStats
} | ConvertTo-Json -Depth 6 -Compress

$html = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Olist E-Commerce Retention &amp; RFM Segmentation Dashboard</title>
<style>
  :root {
    --bg: #0f172a;
    --panel: #1e293b;
    --panel-alt: #162032;
    --border: #334155;
    --text: #f1f5f9;
    --muted: #94a3b8;
    --accent: #38bdf8;
    --accent2: #818cf8;
    --green: #34d399;
    --amber: #fbbf24;
    --red: #f87171;
  }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    background: var(--bg);
    color: var(--text);
    line-height: 1.45;
  }
  header {
    padding: 24px 32px 16px;
    border-bottom: 1px solid var(--border);
    background: linear-gradient(135deg, #0f172a 0%, #1e293b 100%);
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: center;
    gap: 12px;
  }
  header h1 { margin: 0; font-size: 1.5rem; font-weight: 700; letter-spacing: -0.02em; }
  header p { margin: 4px 0 0; color: var(--muted); font-size: 0.9rem; }
  .badge {
    background: rgba(56, 189, 248, 0.14);
    color: var(--accent);
    border: 1px solid rgba(56, 189, 248, 0.35);
    padding: 6px 12px;
    border-radius: 999px;
    font-size: 0.8rem;
    font-weight: 600;
  }
  main { max-width: 1400px; margin: 0 auto; padding: 24px 32px 48px; }
  .kpi-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
    gap: 16px;
    margin-bottom: 24px;
  }
  .kpi {
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 16px 18px;
  }
  .kpi .label { color: var(--muted); font-size: 0.78rem; text-transform: uppercase; letter-spacing: 0.05em; }
  .kpi .value { font-size: 1.65rem; font-weight: 700; margin: 6px 0 4px; color: #fff; }
  .kpi .sub { font-size: 0.8rem; color: var(--muted); }
  .tabs {
    display: flex;
    gap: 8px;
    margin-bottom: 20px;
    flex-wrap: wrap;
  }
  .tab-btn {
    background: var(--panel);
    color: var(--muted);
    border: 1px solid var(--border);
    padding: 9px 16px;
    border-radius: 8px;
    cursor: pointer;
    font-weight: 600;
    font-size: 0.88rem;
  }
  .tab-btn.active {
    background: var(--accent);
    color: #0f172a;
    border-color: var(--accent);
  }
  .section { display: none; }
  .section.active { display: block; }
  .grid-2 {
    display: grid;
    grid-template-columns: 1.25fr 1fr;
    gap: 20px;
    margin-bottom: 20px;
  }
  @media (max-width: 1024px) { .grid-2 { grid-template-columns: 1fr; } }
  .card {
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 18px 20px;
    margin-bottom: 20px;
  }
  .card-header {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 14px;
    flex-wrap: wrap;
    gap: 10px;
  }
  .card h2 { margin: 0; font-size: 1.05rem; font-weight: 600; }
  .card .hint { color: var(--muted); font-size: 0.8rem; }
  .toggle-btn {
    background: var(--panel-alt);
    color: var(--accent);
    border: 1px solid var(--border);
    padding: 5px 10px;
    border-radius: 6px;
    cursor: pointer;
    font-size: 0.78rem;
    font-weight: 600;
  }
  .table-wrap { overflow-x: auto; }
  table { width: 100%; border-collapse: collapse; font-size: 0.82rem; }
  th, td { padding: 8px 10px; text-align: right; border-bottom: 1px solid rgba(51, 65, 85, 0.7); }
  th:first-child, td:first-child { text-align: left; }
  th { color: var(--muted); font-weight: 600; cursor: pointer; white-space: nowrap; }
  .heat-cell {
    border-radius: 4px;
    font-weight: 600;
    font-size: 0.75rem;
    text-align: center !important;
    min-width: 46px;
  }
  .bar-row { margin-bottom: 11px; }
  .bar-meta { display: flex; justify-content: space-between; font-size: 0.82rem; margin-bottom: 4px; }
  .bar-track { background: #0f172a; border-radius: 6px; height: 10px; overflow: hidden; display: flex; }
  .bar-fill { height: 100%; border-radius: 6px; }
  .rec-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
    gap: 16px;
  }
  .rec-card {
    background: var(--panel-alt);
    border: 1px solid var(--border);
    border-left: 4px solid var(--accent);
    border-radius: 10px;
    padding: 16px 18px;
  }
  .rec-card h3 { margin: 0 0 8px; font-size: 0.98rem; color: #fff; }
  .rec-card p { margin: 6px 0; font-size: 0.85rem; color: #cbd5e1; }
  .pill {
    display: inline-block;
    padding: 2px 8px;
    border-radius: 999px;
    font-size: 0.74rem;
    font-weight: 600;
    margin-bottom: 6px;
  }
  svg { width: 100%; height: auto; display: block; }
</style>
</head>
<body>
<header>
  <div>
    <h1>Olist E-Commerce Retention &amp; RFM Segmentation</h1>
    <p>PostgreSQL Cohort &amp; Window-Function Analytics &bull; Delivered Orders (Sep 2016 – Aug 2018)</p>
  </div>
  <span class="badge">93,358 Unique Customers &bull; 96,478 Orders</span>
</header>

<main>
  <div class="kpi-grid" id="kpi-grid"></div>

  <div class="tabs">
    <button class="tab-btn active" data-tab="cohorts">1. Cohort Retention</button>
    <button class="tab-btn" data-tab="segments">2. RFM Segments</button>
    <button class="tab-btn" data-tab="drivers">3. Delivery, Categories &amp; States</button>
    <button class="tab-btn" data-tab="recs">4. Targeting Recommendations</button>
  </div>

  <section id="tab-cohorts" class="section active">
    <div class="card">
      <div class="card-header">
        <div>
          <h2>Monthly Cohort Retention Matrix (2017-01 to 2018-08)</h2>
          <div class="hint">Cell shows % of original cohort placing a delivered order in Month N (Months 1–12 color-scaled separately from Month 0)</div>
        </div>
        <button class="toggle-btn" id="toggle-m0">Hide Month 0 (Zoom Repeat Months)</button>
      </div>
      <div class="table-wrap" id="cohort-matrix"></div>
    </div>

    <div class="card">
      <div class="card-header">
        <div>
          <h2>Weighted Retention Curve (Months 1–12)</h2>
          <div class="hint">Total active repeat customers divided by total exposed cohort customers at each month offset</div>
        </div>
      </div>
      <div id="retention-curve"></div>
    </div>
  </section>

  <section id="tab-segments" class="section">
    <div class="grid-2">
      <div class="card">
        <div class="card-header">
          <div>
            <h2>Customer Share vs. Revenue Share by RFM Segment</h2>
            <div class="hint">Blue = % of Customers &bull; Emerald = % of Delivered Revenue</div>
          </div>
        </div>
        <div id="segment-bars"></div>
      </div>
      <div class="card">
        <div class="card-header">
          <div>
            <h2>Segment LTV vs. Average Recency (Days)</h2>
            <div class="hint">Bubble size proportional to customer count</div>
          </div>
        </div>
        <div id="segment-scatter"></div>
      </div>
    </div>

    <div class="card">
      <div class="card-header">
        <h2>RFM Segment Breakdown (Click Headers to Sort)</h2>
      </div>
      <div class="table-wrap" id="segment-table"></div>
    </div>
  </section>

  <section id="tab-drivers" class="section">
    <div class="grid-2">
      <div class="card">
        <div class="card-header">
          <h2>First-Order Delivery Timeliness Impact</h2>
          <span class="hint">Late deliveries cut review scores by 1.73 stars &amp; lower repeat rate by 17%</span>
        </div>
        <div id="delivery-impact"></div>
      </div>
      <div class="card">
        <div class="card-header">
          <h2>Top 10 States by Acquired Customers</h2>
          <span class="hint">Avg delivery days, late %, review score &amp; repeat rate</span>
        </div>
        <div class="table-wrap" id="state-table"></div>
      </div>
    </div>

    <div class="card">
      <div class="card-header">
        <div>
          <h2>Top 15 Acquisition Categories (First-Order Volume vs. Repeat Rate)</h2>
          <div class="hint">Home &amp; living categories (furniture_decor, bed_bath_table) retain nearly 2.8x better than electronics</div>
        </div>
      </div>
      <div class="table-wrap" id="category-table"></div>
    </div>
  </section>

  <section id="tab-recs" class="section">
    <div class="card">
      <div class="card-header">
        <h2>Actionable Customer-Targeting Recommendations</h2>
        <span class="hint">Grounded in PostgreSQL cohort &amp; RFM outputs</span>
      </div>
      <div class="rec-grid">
        <div class="rec-card">
          <span class="pill" style="background:rgba(56,189,248,0.16);color:#38bdf8;">Priority 1 &bull; 30-Day Window</span>
          <h3>1. Target Recent High-Value One-Timers Within 30–45 Days</h3>
          <p><strong>Who:</strong> <code>Recent High-Value One-Timers</code> (<strong>14,392 customers</strong>, 15.42% of base, <strong>R$ 4.35M / 28.20%</strong> of revenue, avg LTV R$ 302.21, avg review 4.13).</p>
          <p><strong>Why:</strong> Overall repeat rate is 3.00%, and half of all repeat orders occur within <strong>29.5 days</strong> (median). After Month 2, retention drops below 0.40%.</p>
          <p><strong>Action:</strong> Trigger automated replenishment/bundle offers at Day 14–30 post-delivery, prioritizing high-repeat acquisition categories like <code>bed_bath_table</code> (4.42% repeat) and <code>furniture_decor</code> (4.61%).</p>
        </div>

        <div class="rec-card" style="border-left-color:#34d399;">
          <span class="pill" style="background:rgba(52,211,153,0.16);color:#34d399;">Priority 2 &bull; Repeat Base</span>
          <h3>2. Retain Champions &amp; Win Back At-Risk Repeat Buyers</h3>
          <p><strong>Who:</strong> <code>At-Risk Repeat Buyers</code> (<strong>989 customers</strong>, avg recency 382.7 days, avg LTV R$ 291.77) and <code>Champions</code> (<strong>983 customers</strong>, avg LTV <strong>R$ 372.91</strong>, 2.18 orders).</p>
          <p><strong>Why:</strong> Repeat buyers (only 3.00% of customers) generate 2x–3x higher LTV than low-value one-timers (R$ 72.71) and already trust the marketplace (4.21–4.28 avg review).</p>
          <p><strong>Action:</strong> Launch a targeted VIP win-back perk (free shipping threshold or installment bonus) for <code>At-Risk Repeat Buyers</code> and early-access / loyalty perks for <code>Champions</code> &amp; <code>Loyal Repeat Buyers</code>.</p>
        </div>

        <div class="rec-card" style="border-left-color:#f87171;">
          <span class="pill" style="background:rgba(248,113,113,0.16);color:#f87171;">Priority 3 &bull; Fulfillment Gate</span>
          <h3>3. Exclude &amp; Recover Late-Delivery Buyers Before Promo Blasts</h3>
          <p><strong>Who:</strong> Customers with late first orders (<strong>7,605 buyers</strong>, 8.15%) and high-delay states such as <code>RJ</code> (13.48% late, 15.3 days) &amp; <code>BA</code> (14.06% late, 19.4 days), plus <code>Loyal Repeat Buyers</code> (16.41% late).</p>
          <p><strong>Why:</strong> Late deliveries crush review scores from <strong>4.29 to 2.56</strong> and reduce repeat purchase rate from <strong>3.04% to 2.52%</strong>.</p>
          <p><strong>Action:</strong> Suppress marketing promos until post-delivery recovery/voucher resolution for late/low-review orders, and tighten carrier SLAs in RJ/Northeast corridors.</p>
        </div>
      </div>
    </div>
  </section>
</main>

<script>
const DATA = __PAYLOAD__;

const fmtInt = n => Number(n).toLocaleString("en-US");
const fmtCur = n => "R$ " + Number(n).toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
const fmtM   = n => "R$ " + (Number(n) / 1e6).toFixed(2) + "M";

// KPI cards
const totalRev = DATA.segments.reduce((s, r) => s + Number(r.total_revenue), 0);
const kpis = [
  { label: "Total Unique Customers", value: fmtInt(DATA.repeat.total_unique_customers), sub: "Delivered orders (Sep 2016 – Aug 2018)" },
  { label: "Delivered Revenue", value: fmtM(totalRev), sub: "Avg customer LTV: R$ " + (totalRev / Number(DATA.repeat.total_unique_customers)).toFixed(2) },
  { label: "Repeat Purchase Rate", value: DATA.repeat.repeat_purchase_rate_pct + "%", sub: fmtInt(DATA.repeat.repeat_customers) + " repeat customers (2+ orders)" },
  { label: "Median Time to 2nd Order", value: DATA.repeat.median_days_between_orders + " days", sub: "Mean interval: " + DATA.repeat.avg_days_between_orders + " days" },
  { label: "Late Delivery Impact", value: "-1.73 ★", sub: "2.56★ late vs 4.29★ on-time (2.52% vs 3.04% repeat)" }
];
document.getElementById("kpi-grid").innerHTML = kpis.map(k => `
  <div class="kpi">
    <div class="label">${k.label}</div>
    <div class="value">${k.value}</div>
    <div class="sub">${k.sub}</div>
  </div>
`).join("");

// Tabs
document.querySelectorAll(".tab-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    document.querySelectorAll(".tab-btn").forEach(b => b.classList.remove("active"));
    document.querySelectorAll(".section").forEach(s => s.classList.remove("active"));
    btn.classList.add("active");
    document.getElementById("tab-" + btn.dataset.tab).classList.add("active");
  });
});

// Cohort matrix (2017-01 .. 2018-08, months 0..12)
let hideM0 = false;
function renderCohortMatrix() {
  const rowsMap = new Map();
  DATA.cohort.forEach(r => {
    if (r.cohort_label < "2017-01") return;
    if (!rowsMap.has(r.cohort_label)) rowsMap.set(r.cohort_label, { size: Number(r.cohort_size), cols: {} });
    rowsMap.get(r.cohort_label).cols[Number(r.cohort_index)] = Number(r.retention_rate_pct);
  });
  const startIdx = hideM0 ? 1 : 0;
  const maxIdx = 12;
  let html = "<table><thead><tr><th>Cohort</th><th>Size</th>";
  for (let i = startIdx; i <= maxIdx; i++) html += `<th style="text-align:center">M${i}</th>`;
  html += "</tr></thead><tbody>";

  rowsMap.forEach((info, label) => {
    html += `<tr><td><strong>${label}</strong></td><td>${fmtInt(info.size)}</td>`;
    for (let i = startIdx; i <= maxIdx; i++) {
      const val = info.cols[i];
      if (val === undefined) {
        html += `<td style="text-align:center;color:#475569">—</td>`;
      } else if (i === 0) {
        html += `<td class="heat-cell" style="background:rgba(56,189,248,0.22);color:#e0f2fe">100%</td>`;
      } else {
        const alpha = Math.min(0.85, Math.max(0.08, val / 0.75));
        html += `<td class="heat-cell" style="background:rgba(52,211,153,${alpha.toFixed(2)});color:#f8fafc">${val.toFixed(2)}%</td>`;
      }
    }
    html += "</tr>";
  });
  html += "</tbody></table>";
  document.getElementById("cohort-matrix").innerHTML = html;
}
renderCohortMatrix();
document.getElementById("toggle-m0").addEventListener("click", e => {
  hideM0 = !hideM0;
  e.target.textContent = hideM0 ? "Show Month 0 (100%)" : "Hide Month 0 (Zoom Repeat Months)";
  renderCohortMatrix();
});

// Weighted retention curve (Months 1..12 across 2017-01..2018-08)
(function renderRetentionCurve() {
  const byMonth = new Map();
  const cohortSizes = new Map();
  DATA.cohort.forEach(r => {
    if (r.cohort_label < "2017-01") return;
    cohortSizes.set(r.cohort_label, Number(r.cohort_size));
  });
  const cohortList = Array.from(cohortSizes.keys()).sort();
  const points = [];
  for (let m = 1; m <= 12; m++) {
    let activeSum = 0;
    let exposedSum = 0;
    cohortList.forEach(lbl => {
      // Check if cohort has reached month m by 2018-08
      const [y, mo] = lbl.split("-").map(Number);
      const monthsElapsed = (2018 - y) * 12 + (8 - mo);
      if (monthsElapsed >= m) {
        exposedSum += cohortSizes.get(lbl);
        const match = DATA.cohort.find(c => c.cohort_label === lbl && Number(c.cohort_index) === m);
        if (match) activeSum += Number(match.active_customers);
      }
    });
    points.push({ m, pct: exposedSum ? (100 * activeSum / exposedSum) : 0, active: activeSum, exposed: exposedSum });
  }

  const w = 820, h = 220, padL = 48, padR = 20, padT = 20, padB = 34;
  const maxY = 0.6;
  const x = m => padL + ((m - 1) / 11) * (w - padL - padR);
  const y = v => h - padB - (Math.min(v, maxY) / maxY) * (h - padT - padB);
  const pathD = points.map((p, idx) => `${idx === 0 ? "M" : "L"} ${x(p.m).toFixed(1)} ${y(p.pct).toFixed(1)}`).join(" ");

  let svg = `<svg viewBox="0 0 ${w} ${h}">`;
  [0, 0.15, 0.30, 0.45, 0.60].forEach(tick => {
    const yy = y(tick);
    svg += `<line x1="${padL}" y1="${yy}" x2="${w - padR}" y2="${yy}" stroke="#334155" stroke-dasharray="3,3" />`;
    svg += `<text x="${padL - 8}" y="${yy + 4}" fill="#94a3b8" font-size="11" text-anchor="end">${tick.toFixed(2)}%</text>`;
  });
  svg += `<path d="${pathD}" fill="none" stroke="#38bdf8" stroke-width="3" />`;
  points.forEach(p => {
    const cx = x(p.m), cy = y(p.pct);
    svg += `<circle cx="${cx}" cy="${cy}" r="4.5" fill="#34d399" stroke="#0f172a" stroke-width="1.5"><title>Month ${p.m}: ${p.pct.toFixed(2)}% (${p.active} / ${fmtInt(p.exposed)})</title></circle>`;
    svg += `<text x="${cx}" y="${h - 10}" fill="#94a3b8" font-size="11" text-anchor="middle">M${p.m}</text>`;
    svg += `<text x="${cx}" y="${cy - 9}" fill="#e2e8f0" font-size="10" text-anchor="middle">${p.pct.toFixed(2)}%</text>`;
  });
  svg += "</svg>";
  document.getElementById("retention-curve").innerHTML = svg;
})();

// Segment comparison bars
(function renderSegmentBars() {
  const maxPct = 30;
  document.getElementById("segment-bars").innerHTML = DATA.segments.map(s => `
    <div class="bar-row">
      <div class="bar-meta">
        <span><strong>${s.customer_segment}</strong></span>
        <span style="color:#94a3b8">${s.pct_of_customers}% cust &bull; ${s.pct_of_revenue}% rev</span>
      </div>
      <div class="bar-track" style="margin-bottom:4px">
        <div class="bar-fill" style="width:${(Number(s.pct_of_customers)/maxPct*100).toFixed(1)}%;background:#38bdf8"></div>
      </div>
      <div class="bar-track">
        <div class="bar-fill" style="width:${(Number(s.pct_of_revenue)/maxPct*100).toFixed(1)}%;background:#34d399"></div>
      </div>
    </div>
  `).join("");
})();

// Segment scatter (Recency vs LTV)
(function renderScatter() {
  const w = 520, h = 320, padL = 54, padR = 24, padT = 20, padB = 42;
  const maxX = 430, maxY = 410;
  const x = v => padL + (v / maxX) * (w - padL - padR);
  const y = v => h - padB - (v / maxY) * (h - padT - padB);

  let svg = `<svg viewBox="0 0 ${w} ${h}">`;
  [100, 200, 300, 400].forEach(t => {
    svg += `<line x1="${padL}" y1="${y(t)}" x2="${w - padR}" y2="${y(t)}" stroke="#334155" stroke-dasharray="3,3" />`;
    svg += `<text x="${padL - 8}" y="${y(t) + 4}" fill="#94a3b8" font-size="10" text-anchor="end">R$ ${t}</text>`;
  });
  [0, 100, 200, 300, 400].forEach(t => {
    svg += `<text x="${x(t)}" y="${h - 14}" fill="#94a3b8" font-size="10" text-anchor="middle">${t}d</text>`;
  });
  svg += `<text x="${w/2}" y="${h - 2}" fill="#94a3b8" font-size="10" text-anchor="middle">Average Recency (Days Since Last Order)</text>`;

  DATA.segments.forEach(s => {
    const cx = x(Number(s.avg_recency_days));
    const cy = y(Number(s.avg_ltv));
    const r = Math.max(6, Math.sqrt(Number(s.customer_count)) * 0.14);
    const isRepeat = Number(s.avg_orders) > 1.05;
    const color = isRepeat ? "#34d399" : (Number(s.avg_ltv) > 200 ? "#38bdf8" : "#94a3b8");
    svg += `<circle cx="${cx.toFixed(1)}" cy="${cy.toFixed(1)}" r="${r.toFixed(1)}" fill="${color}" fill-opacity="0.65" stroke="${color}" stroke-width="1.5"><title>${s.customer_segment}: ${fmtInt(s.customer_count)} customers, LTV R$ ${s.avg_ltv}, Recency ${s.avg_recency_days}d</title></circle>`;
    svg += `<text x="${cx.toFixed(1)}" y="${(cy - r - 4).toFixed(1)}" fill="#e2e8f0" font-size="9.5" text-anchor="middle">${s.customer_segment.replace(" One-Timers","").replace(" Buyers","")}</text>`;
  });
  svg += "</svg>";
  document.getElementById("segment-scatter").innerHTML = svg;
})();

// Sortable Segment Table
let segSort = { key: "total_revenue", dir: -1 };
function renderSegmentTable() {
  const rows = [...DATA.segments].sort((a, b) => {
    const va = isNaN(a[segSort.key]) ? a[segSort.key] : Number(a[segSort.key]);
    const vb = isNaN(b[segSort.key]) ? b[segSort.key] : Number(b[segSort.key]);
    return va > vb ? segSort.dir : va < vb ? -segSort.dir : 0;
  });
  const cols = [
    ["customer_segment", "Segment"],
    ["customer_count", "Customers"],
    ["pct_of_customers", "% Cust"],
    ["total_revenue", "Revenue (R$)"],
    ["pct_of_revenue", "% Rev"],
    ["avg_ltv", "Avg LTV"],
    ["avg_recency_days", "Avg Recency (d)"],
    ["avg_orders", "Avg Orders"],
    ["avg_review_score", "Review ★"],
    ["pct_with_late_delivery", "Late %"]
  ];
  let html = "<table><thead><tr>" + cols.map(([k, l]) => `<th data-k="${k}">${l}</th>`).join("") + "</tr></thead><tbody>";
  rows.forEach(r => {
    html += `<tr>
      <td><strong>${r.customer_segment}</strong></td>
      <td>${fmtInt(r.customer_count)}</td>
      <td>${r.pct_of_customers}%</td>
      <td>${fmtCur(r.total_revenue)}</td>
      <td>${r.pct_of_revenue}%</td>
      <td>R$ ${Number(r.avg_ltv).toFixed(2)}</td>
      <td>${r.avg_recency_days}</td>
      <td>${r.avg_orders}</td>
      <td>${r.avg_review_score}</td>
      <td>${r.pct_with_late_delivery}%</td>
    </tr>`;
  });
  html += "</tbody></table>";
  const el = document.getElementById("segment-table");
  el.innerHTML = html;
  el.querySelectorAll("th").forEach(th => th.addEventListener("click", () => {
    const k = th.dataset.k;
    segSort = { key: k, dir: segSort.key === k ? -segSort.dir : -1 };
    renderSegmentTable();
  }));
}
renderSegmentTable();

// Delivery Impact
document.getElementById("delivery-impact").innerHTML = DATA.delivery.map(d => {
  const color = d.label.startsWith("Late") ? "#f87171" : "#34d399";
  return `
    <div style="background:#162032;border:1px solid #334155;border-left:4px solid ${color};border-radius:10px;padding:14px 16px;margin-bottom:12px;">
      <div style="display:flex;justify-content:space-between;align-items:center;">
        <strong style="font-size:1rem">${d.label}</strong>
        <span style="color:#94a3b8;font-size:0.85rem">${fmtInt(d.customers)} customers</span>
      </div>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-top:10px;">
        <div><div style="color:#94a3b8;font-size:0.75rem">Avg Review</div><div style="font-size:1.25rem;font-weight:700;color:${color}">${d.avg_review} ★</div></div>
        <div><div style="color:#94a3b8;font-size:0.75rem">Repeat Customers</div><div style="font-size:1.25rem;font-weight:700">${fmtInt(d.repeat_customers)}</div></div>
        <div><div style="color:#94a3b8;font-size:0.75rem">Repeat Rate</div><div style="font-size:1.25rem;font-weight:700;color:${color}">${d.repeat_rate}%</div></div>
      </div>
    </div>
  `;
}).join("");

// Top 10 States Table
document.getElementById("state-table").innerHTML = `<table><thead><tr>
  <th>State</th><th>Customers</th><th>Repeat %</th><th>Avg Delivery</th><th>Late %</th><th>Review ★</th>
</tr></thead><tbody>` + DATA.state.slice(0, 10).map(s => `
  <tr>
    <td><strong>${s.customer_state}</strong></td>
    <td>${fmtInt(s.acquired_customers)}</td>
    <td>${s.repeat_rate_pct}%</td>
    <td>${s.avg_delivery_days}d</td>
    <td style="color:${Number(s.late_delivery_pct) > 10 ? '#f87171' : '#e2e8f0'}">${s.late_delivery_pct}%</td>
    <td>${s.avg_review_score}</td>
  </tr>
`).join("") + "</tbody></table>";

// Top 15 Categories Table
document.getElementById("category-table").innerHTML = `<table><thead><tr>
  <th>Category (English)</th><th>Acquired Customers</th><th>Repeat Customers</th><th>Repeat Rate %</th><th>First-Order Revenue</th><th>Avg AOV</th><th>Review ★</th><th>Late %</th>
</tr></thead><tbody>` + DATA.category.slice(0, 15).map(c => `
  <tr>
    <td><strong>${c.category_english}</strong></td>
    <td>${fmtInt(c.acquired_customers)}</td>
    <td>${fmtInt(c.repeat_customers)}</td>
    <td style="color:${Number(c.repeat_rate_pct) >= 3.5 ? '#34d399' : '#e2e8f0'};font-weight:600">${c.repeat_rate_pct}%</td>
    <td>${fmtCur(c.first_order_revenue_total)}</td>
    <td>R$ ${Number(c.avg_first_order_value).toFixed(2)}</td>
    <td>${c.avg_review_score}</td>
    <td>${c.late_delivery_pct}%</td>
  </tr>
`).join("") + "</tbody></table>";
</script>
</body>
</html>
'@

$finalHtml = $html.Replace("__PAYLOAD__", $payload)
$outFile = Join-Path $dashDir "olist_retention_dashboard.html"
[System.IO.File]::WriteAllText($outFile, $finalHtml, [System.Text.UTF8Encoding]::new($false))
Write-Output "Generated $outFile ($((Get-Item $outFile).Length) bytes)"
