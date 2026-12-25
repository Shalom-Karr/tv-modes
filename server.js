// The dashboard: one page on 127.0.0.1, no packages to install. Settings are in config.json.
const http = require('http'), fs = require('fs'), os = require('os'), net = require('net'), path = require('path');
const { spawn, execFile } = require('child_process');
const events = require('./events');

const read = f => JSON.parse(fs.readFileSync(path.resolve(__dirname, f), 'utf8'));
const config = { ...read('config.example.json'), ...(fs.existsSync(path.join(__dirname, 'config.json')) ? read('config.json') : {}) };
const PORT = Number(process.env.TV_PORT) || config.port || 3050;
const HOSTS = [`127.0.0.1:${PORT}`, `localhost:${PORT}`];
const DATA = process.env.TV_DATA || path.join(process.env.LOCALAPPDATA || os.homedir(), 'tv-modes');
const LOG = path.join(DATA, 'switch.log');
const APPLIED = path.join(process.env.LOCALAPPDATA || '', 'Microsoft/PowerToys/FancyZones/applied-layouts.json');
const IDLE_EXIT_MS = 5 * 60000, MODES = ['zones', 'dashboard', 'regular', 'edit'];

// Runs a slow read at most once per period; keeps the last good answer
function cached(ms, load) {
  const c = { value: null, next: 0, busy: null };
  return async () => {
    if (Date.now() > c.next && !c.busy) { let failed = false; c.busy = load().then(v => { c.value = v; }, e => { failed = true; console.error(e.message); }).finally(() => { c.next = Date.now() + (failed ? Math.min(ms, 30000) : ms); c.busy = null; }); }
    if (c.value === null && c.busy) await c.busy;
    return c.value;
  };
}
const command = (cmd, args) => new Promise((ok, no) => execFile(cmd, args, { windowsHide: true, timeout: 20000 }, (e, out) => e ? no(e) : ok(out)).stdin.end());

function parseWeather(w) {
  return { now: Math.round(w.current.temperature_2m), feels: Math.round(w.current.apparent_temperature), code: w.current.weather_code, wind: Math.round(w.current.wind_speed_10m),
    days: w.daily.time.map((date, n) => ({ date, code: w.daily.weather_code[n], high: Math.round(w.daily.temperature_2m_max[n]), low: Math.round(w.daily.temperature_2m_min[n]) })) };
}
const metric = config.weather.unit === 'celsius';
const weather = cached(15 * 60000, async () => {
  const r = await fetch('https://api.open-meteo.com/v1/forecast?' + new URLSearchParams({ latitude: config.weather.latitude, longitude: config.weather.longitude, current: 'temperature_2m,apparent_temperature,weather_code,wind_speed_10m', daily: 'weather_code,temperature_2m_max,temperature_2m_min', forecast_days: 5, timezone: 'auto', temperature_unit: metric ? 'celsius' : 'fahrenheit', wind_speed_unit: metric ? 'kmh' : 'mph' }), { signal: AbortSignal.timeout(20000) });
  if (!r.ok) throw new Error('weather answered ' + r.status);
  return { ...parseWeather(await r.json()), windUnit: metric ? 'km/h' : 'mph' };
});
const sites = cached(2 * 60000, () => Promise.all((config.sites || []).map(async ({ name, url }) => {
  try { const r = await fetch(url, { redirect: 'manual', signal: AbortSignal.timeout(10000) }); await r.body?.cancel(); return { name, up: r.status < 500 }; } catch { return { name, up: false }; }
})));
const isUp = port => new Promise(done => {
  const s = net.connect({ port, host: '127.0.0.1', timeout: 800 });
  s.on('connect', () => { s.destroy(); done(true); }); s.on('error', () => done(false)); s.on('timeout', () => { s.destroy(); done(false); });
});
// Only with an NVIDIA card; without one the page leaves these two bars out
const gpu = cached(5000, async () => {
  const [use, used, total, temp] = (await command('nvidia-smi', ['--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu', '--format=csv,noheader,nounits'])).split(',').map(Number);
  return { use, memPct: Math.round(100 * used / total), temp };
});
const battery = cached(60000, async () => {
  const [pct, state] = (await command('pwsh', ['-NoProfile', '-Command', 'Add-Type -A System.Windows.Forms; $p=[Windows.Forms.SystemInformation]::PowerStatus; "$([int]($p.BatteryLifePercent*100)),$($p.PowerLineStatus)"'])).trim().split(',');
  return { pct: Number(pct), plugged: state === 'Online' };
});
const cpuTotals = () => os.cpus().reduce((t, c) => ({ idle: t.idle + c.times.idle, all: t.all + Object.values(c.times).reduce((a, b) => a + b, 0) }), { idle: 0, all: 0 });
let prev = cpuTotals(), cpu = null;
function sampleCpu() { const now = cpuTotals(), all = now.all - prev.all; if (all > 0) cpu = Math.round(100 * (1 - (now.idle - prev.idle) / all)); prev = now; }
function disks() {
  return 'CDEFGH'.split('').flatMap(d => { try { const s = fs.statfsSync(d + ':/'); return s.blocks ? [{ name: d + ':', freeGb: Math.round(s.bavail * s.bsize / 1e9), usedPct: Math.round(100 * (1 - s.bavail / s.blocks)) }] : []; } catch { return []; } });
}
function zones() {
  let on = false, layout = 0;
  try {
    const last = fs.readFileSync(LOG, 'utf8').trim().split('\n').reverse().find(l => / ok zones=/.test(l));
    on = !!last && / zones=True/.test(last) && new Date(last.slice(0, 19)) > Date.now() - os.uptime() * 1000;
  } catch {}
  try {
    const tv = JSON.parse(fs.readFileSync(APPLIED, 'utf8'))['applied-layouts'].find(a => a.device.monitor === config.tvId);
    layout = Number((tv['applied-layout'].uuid.match(/5F0E65C4A9(\d\d)/) || [])[1]) || 0;
  } catch {}
  return { on, layout };
}
// For the switch to the meeting view: an entry marked as a meeting, from 2 minutes before until its end
const inMeeting = (list, now = Date.now()) => list.some(e => e.meeting && new Date(e.start) - 2 * 60000 <= now && now < new Date(e.end));

const stamp = f => fs.statSync(path.join(__dirname, 'public', f)).mtimeMs;
async function status() {
  const [g, b, services] = await Promise.all([gpu(), battery(), Promise.all((config.services || []).map(async s => ({ name: s.name, up: await isUp(s.port) })))]);
  return { page: stamp('index.html') + stamp('app.js'), zones: zones(), services, disks: disks(), cpu, gpu: g, battery: b, memGb: Math.round((os.totalmem() - os.freemem()) / 2 ** 30), memTotalGb: Math.round(os.totalmem() / 2 ** 30), memPct: Math.round(100 * (1 - os.freemem() / os.totalmem())), upHours: Math.round(os.uptime() / 3600) };
}
const pages = {
  home: async () => { const [w, s] = await Promise.all([weather(), sites()]); return { place: config.weather.name, weather: w, sites: s, events: events.list() }; },
  calendar: async () => ({ events: events.list() }),
  board: async () => read(config.board),
};

let lastSeen = Date.now();
const server = http.createServer(async (req, res) => {
  const send = (code, out, type = 'application/json') => { res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store', 'X-Frame-Options': 'DENY' }); res.end(typeof out === 'string' ? out : JSON.stringify(out)); };
  // Other websites must not be able to talk to this server through your browser
  if (!HOSTS.includes(req.headers.host)) return send(403, { error: 'bad host' });
  lastSeen = Date.now();
  try {
    const url = new URL(req.url, 'http://localhost'), [, , action, id] = url.pathname.split('/');
    if (req.method === 'GET') {
      if (url.pathname === '/') return send(200, fs.readFileSync(path.join(__dirname, 'public/index.html'), 'utf8').replace('<title>TV Dashboard', url.searchParams.has('own') ? '<title>My Dashboard' : '<title>TV Dashboard'), 'text/html; charset=utf-8');
      if (url.pathname === '/app.js') return send(200, fs.readFileSync(path.join(__dirname, 'public/app.js'), 'utf8'), 'text/javascript; charset=utf-8');
      if (url.pathname === '/api/meeting') return send(200, { now: inMeeting(events.list()) });
      if (url.pathname === '/api/status') return send(200, await status());
      if (action === 'page' && Object.hasOwn(pages, id)) return send(200, await pages[id]());
    }
    if (req.method === 'POST') {
      if (!HOSTS.some(h => req.headers.origin === `http://${h}`)) return send(403, { error: 'bad origin' });
      if (action === 'event-remove') return events.remove(id) ? send(200, { ok: true }) : send(404, { error: 'That entry is already gone.' });
      const layout = action === 'layout' && /^([1-9]|10)$/.test(id);
      if (layout || (action === 'mode' && MODES.includes(id))) {
        const p = spawn('pwsh.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(__dirname, 'tv-mode.ps1'), ...(layout ? ['layout', '-Layout', id] : [id])], { stdio: 'ignore', windowsHide: true });
        p.on('error', e => console.error(e.message)); p.unref();
        return send(202, { ok: true });
      }
    }
    send(404, { error: 'not found' });
  } catch (e) { console.error(e); send(500, { error: 'Something went wrong on the dashboard.' }); }
});

if (require.main === module) {
  server.listen(PORT, '127.0.0.1', () => console.log(`http://127.0.0.1:${PORT}/`));
  setInterval(sampleCpu, 3000);
  // Nobody is looking: stop. tv-mode.ps1 starts it again with the dashboard
  setInterval(() => { if (Date.now() - lastSeen > IDLE_EXIT_MS) process.exit(0); }, 30000);
}
module.exports = { server, inMeeting, parseWeather, config };
