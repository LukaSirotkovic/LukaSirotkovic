// Builds the GitHub stats cards (stats.svg, stats-mobile.svg) in the same style as the
// About me cards. Runs daily in .github/workflows/profile.yml and writes into the
// folder given as the first argument (default: dist).
//
// Env: GH_USER (login), GH_TOKEN (a token of that user, so private contributions count).
// For a local preview without a token: STATS_FIXTURE=path/to/data.json node scripts/stats.mjs out

import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const outDir = process.argv[2] || 'dist';
const user = process.env.GH_USER;
const token = process.env.GH_TOKEN;

// Tokyo Night palette, same as scripts/make-cards.ps1
const C = {
  bg: '#1a1b27', purple: '#bb9af7', blue: '#7aa2f7', pink: '#f7768e',
  amber: '#e0af68', cyan: '#7dcfff', green: '#9ece6a',
};
const LANG_COLORS = [C.blue, C.purple, C.pink, C.amber, C.cyan];
const FONT = "'Segoe UI', Ubuntu, 'Helvetica Neue', Arial, sans-serif";

// ---------- data ----------
async function loadData() {
  if (process.env.STATS_FIXTURE) return JSON.parse(readFileSync(process.env.STATS_FIXTURE, 'utf8').replace(/^﻿/, ''));
  if (!user || !token) throw new Error('GH_USER and GH_TOKEN must be set');

  const query = `query($login: String!) {
    user(login: $login) {
      contributionsCollection {
        contributionCalendar {
          totalContributions
          weeks { contributionDays { date contributionCount } }
        }
      }
      repositories(ownerAffiliations: OWNER, isFork: false, first: 100) {
        nodes { languages(first: 10, orderBy: { field: SIZE, direction: DESC }) { edges { size node { name } } } }
      }
    }
  }`;
  const res = await fetch('https://api.github.com/graphql', {
    method: 'POST',
    headers: { Authorization: `bearer ${token}`, 'Content-Type': 'application/json', 'User-Agent': 'profile-stats' },
    body: JSON.stringify({ query, variables: { login: user } }),
  });
  const json = await res.json();
  if (!res.ok || json.errors) throw new Error(`GitHub API error: ${res.status} ${JSON.stringify(json.errors || json)}`);

  const u = json.data.user;
  const cal = u.contributionsCollection.contributionCalendar;
  const langs = {};
  for (const repo of u.repositories.nodes) {
    for (const e of repo.languages.edges) langs[e.node.name] = (langs[e.node.name] || 0) + e.size;
  }
  return {
    total: cal.totalContributions,
    days: cal.weeks.flatMap((w) => w.contributionDays).map((d) => ({ date: d.date, count: d.contributionCount })),
    langs,
  };
}

function summarize({ total, days, langs }) {
  days = [...days].sort((a, b) => a.date.localeCompare(b.date));

  // current streak: today may still be empty, then the streak runs up to yesterday
  let i = days.length - 1;
  if (i >= 0 && days[i].count === 0) i--;
  let current = 0;
  for (; i >= 0 && days[i].count > 0; i--) current++;

  let longest = 0, run = 0;
  for (const d of days) { run = d.count > 0 ? run + 1 : 0; longest = Math.max(longest, run); }

  const active = days.filter((d) => d.count > 0).length;

  const byMonth = new Map();
  for (const d of days) { const m = d.date.slice(0, 7); byMonth.set(m, (byMonth.get(m) || 0) + d.count); }
  const months = [...byMonth.entries()].slice(-12).map(([m, n]) => ({ m, n }));

  const sum = Object.values(langs).reduce((a, b) => a + b, 0) || 1;
  const top = Object.entries(langs).sort((a, b) => b[1] - a[1]).slice(0, 5)
    .map(([name, size], k) => ({ name, pct: (size / sum) * 100, color: LANG_COLORS[k] }));

  return { total, current, longest, active, months, top };
}

// ---------- drawing (mirrors Frame/Tile in make-cards.ps1) ----------
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const fmt = (n) => n.toLocaleString('en-US');

function style() {
  return `<style>
    .glow { animation: pulse 4s ease-in-out infinite; }
    @keyframes pulse { 0%, 100% { opacity: 1; } 50% { opacity: .45; } }
    text { font-family: ${FONT}; }
    .t { font-size: 20px; font-weight: 700; fill: #e6edf3; }
    .d { font-size: 13px; fill: #a9b1d6; }
    .big { font-size: 40px; font-weight: 800; }
    .v { font-size: 22px; font-weight: 700; }
    .u { font-size: 13px; font-weight: 600; }
    .k { font-size: 12px; fill: #737aa2; }
  </style>`;
}

function frame(x, y, w, h, acc, id) {
  return `<defs>
    <linearGradient id="b${id}" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="${acc}" stop-opacity=".9"/><stop offset=".45" stop-color="${acc}" stop-opacity=".2"/><stop offset="1" stop-color="#ffffff" stop-opacity=".06"/>
    </linearGradient>
    <radialGradient id="g${id}" cx="1" cy="0" r="1">
      <stop offset="0" stop-color="${acc}" stop-opacity=".2"/><stop offset=".65" stop-color="${acc}" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect x="${x + 1}" y="${y + 1}" width="${w - 2}" height="${h - 2}" rx="16" fill="${C.bg}"/>
  <rect x="${x + 1}" y="${y + 1}" width="${w - 2}" height="${h - 2}" rx="16" fill="url(#g${id})" class="glow"/>
  <rect x="${x + 1}" y="${y + 1}" width="${w - 2}" height="${h - 2}" rx="16" fill="none" stroke="url(#b${id})" stroke-width="1.5"/>`;
}

function tile(x, y, acc, icon) {
  return `<rect x="${x}" y="${y}" width="48" height="48" rx="12" fill="${acc}" fill-opacity=".14" stroke="${acc}" stroke-opacity=".35"/>
  <g transform="translate(${x + 12} ${y + 12})" fill="none" stroke="${acc}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${icon}</g>`;
}

const ICON = {
  activity: '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
  code: '<polyline points="16 18 22 12 16 6"/><polyline points="8 6 2 12 8 18"/>',
};

const CARD_H = 236;

function activityCard(s, x, y, w, id) {
  const acc = C.cyan;
  // monthly bars, right-aligned in the card
  const bw = 10, gap = 5, barsH = 58, n = s.months.length;
  const bx0 = x + w - 28 - (n * bw + (n - 1) * gap), by0 = y + 92;
  const max = Math.max(1, ...s.months.map((m) => m.n));
  const bars = s.months.map((m, k) => {
    const h = Math.max(3, Math.round((m.n / max) * barsH));
    return `<rect x="${bx0 + k * (bw + gap)}" y="${by0 + barsH - h}" width="${bw}" height="${h}" rx="3" fill="url(#bar${id})"/>`;
  }).join('');
  const first = s.months[0]?.m, last = s.months[n - 1]?.m;
  const mon = (m) => new Date(`${m}-01T00:00:00Z`).toLocaleString('en-US', { month: 'short', timeZone: 'UTC' });

  const col = (cx, value, unit, label, color) =>
    `<text x="${cx}" y="${y + 196}"><tspan class="v" fill="${color}">${fmt(value)}</tspan><tspan class="u" fill="${color}" dx="4">${unit}</tspan></text>
     <text x="${cx}" y="${y + 216}" class="k">${label}</text>`;
  const third = (w - 56) / 3;

  return `${frame(x, y, w, CARD_H, acc, id)}
  <defs><linearGradient id="bar${id}" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="${C.blue}"/><stop offset="1" stop-color="${acc}"/></linearGradient>
  <linearGradient id="num${id}" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${acc}"/><stop offset="1" stop-color="${C.blue}"/></linearGradient></defs>
  ${tile(x + 28, y + 26, acc, ICON.activity)}
  <text x="${x + 92}" y="${y + 57}" class="t">Activity</text>
  <text x="${x + 28}" y="${y + 134}" class="big" fill="url(#num${id})">${fmt(s.total)}</text>
  <text x="${x + 28}" y="${y + 156}" class="d">contributions in the last year</text>
  ${bars}
  <text x="${bx0}" y="${by0 + barsH + 16}" class="k">${mon(first)}</text>
  <text x="${bx0 + n * bw + (n - 1) * gap}" y="${by0 + barsH + 16}" class="k" text-anchor="end">${mon(last)}</text>
  ${col(x + 28, s.current, s.current === 1 ? 'day' : 'days', 'Current streak', C.green)}
  ${col(x + 28 + third, s.longest, s.longest === 1 ? 'day' : 'days', 'Longest streak', C.amber)}
  ${col(x + 28 + third * 2, s.active, 'days', 'Active days', C.purple)}`;
}

function languagesCard(s, x, y, w, id) {
  const acc = C.purple;
  const bx = x + 28, bwid = w - 56, by = y + 92;
  let cx = bx;
  const segs = s.top.map((l, k) => {
    const sw = k === s.top.length - 1 ? bx + bwid - cx : (l.pct / s.top.reduce((a, b) => a + b.pct, 0)) * bwid;
    const r = `<rect x="${cx.toFixed(1)}" y="${by}" width="${Math.max(0, sw).toFixed(1)}" height="10" fill="${l.color}"/>`;
    cx += sw;
    return r;
  }).join('');
  const rows = s.top.map((l, k) => {
    const colX = k < 3 ? bx : bx + bwid / 2 + 12;
    const ry = y + 140 + (k % 3) * 28;
    const pctX = k < 3 ? bx + bwid / 2 - 12 : bx + bwid;
    return `<circle cx="${colX + 5}" cy="${ry - 5}" r="5" fill="${l.color}"/>
      <text x="${colX + 18}" y="${ry}" style="font-size:14px;font-weight:600" fill="#e6edf3">${esc(l.name)}</text>
      <text x="${pctX}" y="${ry}" class="d" text-anchor="end">${l.pct.toFixed(1)}%</text>`;
  }).join('');

  return `${frame(x, y, w, CARD_H, acc, id)}
  <defs><clipPath id="clip${id}"><rect x="${bx}" y="${by}" width="${bwid}" height="10" rx="5"/></clipPath></defs>
  ${tile(x + 28, y + 26, acc, ICON.code)}
  <text x="${x + 92}" y="${y + 57}" class="t">Top languages</text>
  <g clip-path="url(#clip${id})">${segs}</g>
  ${rows}`;
}

function svg(w, h, label, body) {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" role="img" aria-label="${esc(label)}">
${style()}
${body}
</svg>
`;
}

// ---------- main ----------
const s = summarize(await loadData());
const label = `${s.total} contributions in the last year. Current streak ${s.current} days, longest streak ${s.longest} days, ${s.active} active days. ` +
  `Top languages: ${s.top.map((l) => `${l.name} ${l.pct.toFixed(1)}%`).join(', ')}.`;

mkdirSync(outDir, { recursive: true });
writeFileSync(join(outDir, 'stats.svg'),
  svg(840, CARD_H, label, activityCard(s, 0, 0, 412, 'a') + languagesCard(s, 428, 0, 412, 'l')));
writeFileSync(join(outDir, 'stats-mobile.svg'),
  svg(420, CARD_H * 2 + 16, label, activityCard(s, 0, 0, 420, 'a') + languagesCard(s, 0, CARD_H + 16, 420, 'l')));
console.log(`stats: ${label}`);
