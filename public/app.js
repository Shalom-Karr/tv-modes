const $ = id => document.getElementById(id);
const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
const time = t => new Date(t).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
const acts = [...document.querySelectorAll('[data-act]')];
let data = null, current = '';

function tick() { const d = new Date(); $('time').textContent = time(d); $('date').textContent = d.toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' }); }
async function get(url) { const r = await fetch(url); if (!r.ok) throw new Error(r.status); return r.json(); }
async function post(url) {
  try { const r = await fetch(url, { method: 'POST' }), out = await r.json().catch(() => ({})); return r.ok ? { ok: true } : { error: out.error || 'That did not work.' }; } catch { return { error: 'The dashboard server is not answering.' }; }
}
acts.forEach(b => b.onclick = async () => {
  acts.forEach(x => x.disabled = true); $('msg').textContent = 'Switching';
  const r = await post('/api/' + b.dataset.act);
  if (r.ok) { await new Promise(ok => setTimeout(ok, 5000)); $('msg').textContent = ''; await load(); } else $('msg').textContent = r.error;
  acts.forEach(x => x.disabled = false);
});
const failed = e => { console.error(e); $('msg').dataset.off = 1; $('msg').textContent = 'Not updating'; };

const bar = (pct, color) => { const b = el('span', 'bar'), i = el('i'); i.style.width = pct + '%'; i.style.setProperty('--c', color); b.append(i); return b; };
function meter(label, text, pct) { const m = el('div'), r = el('div', 'row'); r.append(el('span', '', label), el('span', '', text)); m.append(r, bar(pct, pct >= 90 ? 'var(--red)' : pct >= 75 ? 'var(--warm)' : 'var(--teal)')); return m; }
async function load() {
  try {
    const s = await get('/api/status');
    if (data && data.page !== s.page) return location.reload();
    data = s;
    $('pc').replaceChildren(...[s.cpu != null && meter('Processor', s.cpu + '%', s.cpu), meter('Memory', `${s.memGb} of ${s.memTotalGb} GB`, s.memPct), s.gpu && meter('Graphics', s.gpu.use + '%', s.gpu.use), s.gpu && meter('Graphics memory', s.gpu.memPct + '%', s.gpu.memPct), ...s.disks.map(d => meter('Drive ' + d.name, d.freeGb + ' GB free', d.usedPct))].filter(Boolean));
    $('pcNote').textContent = [s.battery && s.battery.pct <= 100 && `Battery ${s.battery.pct}%${s.battery.plugged ? ', plugged in' : ''}`, `on for ${s.upHours} hours`].filter(Boolean).join(' · ');
    $('ztog').textContent = s.zones.on ? 'Turn off' : 'Turn on'; $('ztog').setAttribute('aria-pressed', s.zones.on);
    acts.filter(b => b.dataset.act.startsWith('layout/')).forEach(b => b.setAttribute('aria-pressed', s.zones.on && b.dataset.act === 'layout/' + s.zones.layout));
    $('stamp').textContent = 'Updated ' + time(Date.now());
    if ($('msg').dataset.off) { delete $('msg').dataset.off; $('msg').textContent = ''; }
  } catch (e) { failed(e); }
}

// ── Calendar ──
const localDay = d => d.toLocaleDateString('en-CA');
const onDay = (e, day) => e.allDay ? e.start <= day && day < e.end : localDay(new Date(e.start)) <= day && day <= localDay(new Date(new Date(e.end) - 1));
const evTime = e => e.allDay ? 'All day' : time(e.start), over = e => !e.allDay && new Date(e.end) < Date.now(), going = e => !e.allDay && !over(e) && new Date(e.start) <= Date.now() ? ' nowev' : '';
function dayList(events, plus) { const d = new Date(); d.setDate(d.getDate() + plus); const day = localDay(d); return { d, list: events.filter(e => onDay(e, day)) }; }
function removable(c, e) { const b = el('button', 'rm', 'Remove'); b.setAttribute('aria-label', 'Remove ' + e.title); b.onclick = async () => { b.disabled = true; const r = await post('/api/event-remove/' + e.id); if (r.ok) loadPage(); else { b.disabled = false; b.textContent = r.error; } }; c.append(b); return c; }
function showCalendar({ events }) {
  const today = dayList(events, 0).list.filter(e => !over(e));
  $('calToday').replaceChildren(...(today.length ? today.map(e => { const c = el('div', 'big-ev' + going(e)); c.append(el('span', '', e.allDay ? 'All day' : `${time(e.start)} to ${time(e.end)}`), el('b', '', e.title), el('span', '', [e.meeting && 'Meeting', e.where].filter(Boolean).join(' · '))); return removable(c, e); }) : [el('p', 'empty', 'Nothing more today.')]));
  $('week').replaceChildren(...[1, 2, 3, 4, 5, 6].map(n => {
    const { d, list } = dayList(events, n), b = el('section', 'box'), h = el('div', 'head'), l = el('div', 'scroll');
    h.append(el('h2', '', d.toLocaleDateString('en-US', { weekday: 'long' })), el('span', 'sub', d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' })));
    l.append(...(list.length ? list.map(e => { const x = el('div', 'dayev'); x.append(el('span', '', evTime(e)), e.title); return removable(x, e); }) : [el('p', 'empty', 'Nothing')])); b.append(h, l); return b;
  }));
}

// ── Home ──
const sky = c => c === 0 ? 'Clear' : c < 3 ? 'Partly cloudy' : c === 3 ? 'Cloudy' : c < 50 ? 'Fog' : c < 58 ? 'Drizzle' : c < 68 ? 'Rain' : c < 78 ? 'Snow' : c < 83 ? 'Showers' : c < 87 ? 'Snow showers' : 'Storms';
function showHome({ place, weather: c, sites, events }) {
  $('place').textContent = place;
  if (c) {
    const m = el('div', 'wxmain'), t = el('div'), g = el('div', 'days');
    t.append(el('div', 'sky', sky(c.code)), el('div', 'sub', `Feels like ${c.feels}°, wind ${c.wind} ${c.windUnit}`)); m.append(el('div', 'nowt', c.now + '°'), t);
    c.days.forEach((x, i) => { const e = el('div'); e.append(el('span', '', i ? new Date(x.date + 'T12:00').toLocaleDateString('en-US', { weekday: 'short' }) : 'Today'), el('b', '', `${x.high}° / ${x.low}°`), el('span', '', sky(x.code))); g.append(e); });
    $('wx').replaceChildren(m, g);
  } else $('wx').replaceChildren(el('p', 'empty', 'Could not read the weather.'));
  const today = dayList(events, 0).list.filter(e => !over(e)).slice(0, 9), next = today.length ? today : events.filter(e => new Date(e.start) > Date.now()).slice(0, 5);
  $('todayNote').textContent = !today.length && next.length ? 'Nothing more today, coming up' : '';
  $('today').replaceChildren(...(next.length ? next.map(e => { const d = el('div', 'line' + going(e)); d.append(el('span', 'tm', today.length ? evTime(e) : new Date(e.allDay ? e.start + 'T12:00' : e.start).toLocaleString('en-US', { weekday: 'short', day: 'numeric', ...(e.allDay ? {} : { hour: 'numeric', minute: '2-digit' }) })), el('b', '', e.title)); return d; }) : [el('p', 'empty', 'Nothing yet. Add an entry with: node events.js add')]));
  $('up').replaceChildren(...[...(sites || []).map(x => [x.name, x.up, x.up ? 'Up' : 'Not answering']), ...(data ? data.services : []).map(x => [x.name, x.up, x.up ? 'Running' : 'Not running'])].map(([name, up, text]) => { const d = el('div', 'line'), i = el('i', 'dot'); if (!up) i.style.setProperty('--c', 'var(--red)'); d.append(i, el('span', '', name), el('span', 'who ' + (up ? '' : 'bad'), text)); return d; }));
}

// ── Board: your own numbers, from the file named in config.json ──
const COLORS = ['teal', 'blue', 'violet', 'warm', 'red'];
function boxed(title, body) { const b = el('section', 'box'), h = el('div', 'head'); h.append(el('h2', '', title)); b.append(h, body); return b; }
function showBoard(d) {
  $('boardTab').textContent = d.title || 'Board'; const out = [], two = el('div', 'two even');
  if (d.example) out.push(el('p', 'example', 'Example with made-up numbers. Put your own file in config.json.'));
  if (d.stats) { const s = el('div'); s.id = 'stats'; s.append(...d.stats.map(x => { const b = el('div', 'box stat'), v = el('b', '', x.value); b.style.setProperty('--c', `var(--${COLORS.includes(x.color) ? x.color : 'teal'})`); b.append(el('span', '', x.label), v, el('small', '', x.note)); return b; })); out.push(s); }
  if (d.days) { const c = el('div', 'cols'), top = Math.max(1, ...d.days.rows.map(r => r[1])); c.append(...d.days.rows.map(([k, v]) => { const x = el('div', 'col'), i = el('i'); i.style.height = 75 * v / top + '%'; x.append(el('b', '', v), i, el('span', '', k)); return x; })); two.append(boxed(d.days.title, c)); }
  if (d.bars) { const c = el('div', 'bars'), top = Math.max(1, ...d.bars.rows.map(r => r[1])); c.append(...d.bars.rows.map(([k, v]) => { const x = el('div', 'barrow'); x.append(el('span', '', k), bar(100 * v / top, 'var(--blue)'), el('b', '', v)); return x; })); two.append(boxed(d.bars.title, c)); }
  if (two.children.length) out.push(two);
  if (d.table) { const w = el('div', 'tbl'), t = el('table'), cells = (tag, r) => { const tr = el('tr'); tr.append(...r.map(x => { const c = el(tag, '', x); if (tag === 'th') c.scope = 'col'; return c; })); return tr; }, h = el('thead'), b = el('tbody'); h.append(cells('th', d.table.head)); b.append(...d.table.rows.map(r => cells('td', r))); t.append(h, b); w.append(t); out.push(boxed(d.table.title, w)); }
  $('p-board').replaceChildren(...out);
}

// ── Tabs ──
const show = { home: showHome, calendar: showCalendar, board: showBoard };
async function loadPage() { const id = current; try { const d = await get('/api/page/' + id); if (id === current) show[id](d); } catch (e) { if (id === current) failed(e); } }
function tab(id) {
  if (!Object.hasOwn(show, id)) id = 'home';
  current = id; document.querySelectorAll('.page').forEach(p => p.hidden = p.id !== 'p-' + id);
  document.querySelectorAll('[data-tab]').forEach(b => { const on = b.dataset.tab === id; b.classList.toggle('now', on); on ? b.setAttribute('aria-current', 'true') : b.removeAttribute('aria-current'); });
  history.replaceState(null, '', location.search + '#' + id); loadPage();
}
document.querySelectorAll('[data-tab]').forEach(b => b.onclick = () => tab(b.dataset.tab));
tick(); setInterval(tick, 1000); load().then(() => tab(location.hash.slice(1))); setInterval(load, 10000); setInterval(loadPage, 60000);
