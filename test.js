// node test.js: calendar, meeting switch, server and page files. Uses a temporary folder and its own port.
const assert = require('assert'), fs = require('fs'), os = require('os'), path = require('path');
const { execFileSync } = require('child_process');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'tv-modes-test-')); process.env.TV_DATA = dir; process.env.TV_PORT = '3997';
const ev = require('./events'), { server, inMeeting, parseWeather } = require('./server');
const eq = assert.deepStrictEqual;
(async () => {
  const e = ev.add({ title: 'Call Sam', date: '2027-01-05', time: '14:30' });
  eq([new Date(e.end) - new Date(e.start), e.meeting, ev.add({ title: 'call sam', date: '2027-01-05', time: '14:30' }).already], [30 * 60000, false, true]);
  eq([ev.add({ title: 'Day off', date: '2027-01-31' })].map(x => [x.allDay, x.end]), [[true, '2027-02-01']]);
  for (const bad of [{ title: 'x', date: '2027-02-30' }, { title: '', date: '2027-02-01' }, { title: 'x', date: '2027-02-01', time: '25:00' }, { title: 'x', date: '2027-02-01', repeat: 'daily' }, { title: 'x', date: '2027-02-01', meeting: true }]) assert.throws(() => ev.add(bad));
  const m = ev.add({ title: 'Lunch', date: '2026-01-01', time: '12:00', repeat: 'weekdays' }), days = () => ev.list().filter(x => x.title === 'Lunch'), first = days()[0], count = days().length;
  assert(count >= 10 && days().every(x => new Date(x.start).getDay() % 6));
  eq([ev.remove(first.id), days().length, ev.remove(m.id), days().length, ev.remove('nope')], [true, count - 1, true, 0, false]);
  assert(execFileSync('node', ['events.js', 'add', '--title', 'Team', '--date', '2027-01-06', '--time', '10:00', '--meeting'], { cwd: __dirname }).toString().includes('(meeting)'));

  const at = m => inMeeting([{ meeting: true, start: '2026-01-07T15:00:00Z', end: '2026-01-07T15:30:00Z' }], Date.parse('2026-01-07T15:00:00Z') + m * 60000);
  eq([at(-3), at(-2), at(29), at(30), inMeeting([{ meeting: false, start: '2026-01-07T15:00:00Z', end: '2027-01-07T15:30:00Z' }], Date.parse('2026-01-07T15:05:00Z'))], [false, true, true, false, false]);
  eq(parseWeather({ current: { temperature_2m: 31.6, apparent_temperature: 25.2, weather_code: 71, wind_speed_10m: 9.7 }, daily: { time: ['2026-01-02'], weather_code: [71], temperature_2m_max: [35.4], temperature_2m_min: [22.6] } }), { now: 32, feels: 25, code: 71, wind: 10, days: [{ date: '2026-01-02', code: 71, high: 35, low: 23 }] });

  await new Promise(ok => server.listen(3997, '127.0.0.1', ok));
  const u = 'http://127.0.0.1:3997', status = async (p, o) => (await fetch(u + p, o)).status;
  eq([await status('/'), await status('/app.js'), await status('/api/page/calendar'), await status('/api/page/board'), await status('/api/page/constructor'), await status('/config.json')], [200, 200, 200, 200, 404, 404]);
  assert((await (await fetch(u + '/?own')).text()).includes('<title>My Dashboard'));
  eq([await status('/api/event-remove/' + e.id, { method: 'POST' }), await status('/api/event-remove/' + e.id, { method: 'POST', headers: { Origin: 'http://example.com' } }), await status('/api/event-remove/' + e.id, { method: 'POST', headers: { Origin: u } }), await status('/api/mode/screens', { method: 'POST', headers: { Origin: u } })], [403, 403, 200, 404]);

  const layouts = JSON.parse(fs.readFileSync(path.join(__dirname, 'layouts.json'), 'utf8'))['custom-layouts'];
  eq(layouts.length, 10); assert(layouts.every(l => l.info['columns-percentage'].reduce((a, b) => a + b) === 10000));
  if (process.platform === 'win32') {
    const ps = "$bad=0; foreach ($f in Get-ChildItem *.ps1) { $e=$null; [void][Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$null,[ref]$e); $bad+=$e.Count }; $bad; @(./tv-mode.ps1 screens).Count";
    const [bad, screens] = execFileSync('pwsh', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', ps], { cwd: __dirname }).toString().trim().split(/\s+/).map(Number);
    eq(bad, 0); assert(screens >= 0);
  }
  console.log('ok');
})().catch(e => { console.error(e); process.exitCode = 1; }).finally(() => { server.close(); server.closeAllConnections(); fs.rmSync(dir, { recursive: true, force: true }); });
