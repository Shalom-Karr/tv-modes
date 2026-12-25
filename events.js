// Calendar entries for the dashboard. The file only grows, so two programs adding at once cannot lose one.
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const FILE = path.join(process.env.TV_DATA || path.join(process.env.LOCALAPPDATA || require('os').homedir(), 'tv-modes'), 'events.jsonl');
const append = row => { fs.mkdirSync(path.dirname(FILE), { recursive: true }); fs.appendFileSync(FILE, JSON.stringify(row) + '\n'); };
const isoDay = d => d.toLocaleDateString('en-CA');

function saved() {
  let text = ''; try { text = fs.readFileSync(FILE, 'utf8'); } catch (e) { if (e.code !== 'ENOENT') throw e; }
  const out = new Map();
  for (const l of text.split('\n').filter(Boolean)) {
    let r; try { r = JSON.parse(l); } catch { continue; }
    if (r.remove) out.delete(r.remove);
    else if (r.skip) { const e = out.get(r.skip); if (e) e.skipped = [...(e.skipped || []), r.date]; }
    else if (r.id) out.set(r.id, r);
  }
  return [...out.values()].sort((a, b) => new Date(a.start) - new Date(b.start));
}
const REPEATS = { weekdays: d => d % 6 !== 0, daily: () => true };
// Repeating entries become one entry per day, from today through two weeks ahead
function list() {
  return saved().flatMap(e => {
    if (!REPEATS[e.repeat]) return [e];
    const out = [], [h, m] = e.time.split(':').map(Number);
    for (let n = 0; n <= 14; n++) {
      const d = new Date(); d.setDate(d.getDate() + n); d.setHours(h, m, 0, 0); const day = isoDay(d);
      if (REPEATS[e.repeat](d.getDay()) && day >= e.date && !(e.skipped || []).includes(day)) out.push({ ...e, id: `${e.id}@${day}`, start: d.toISOString(), end: new Date(+d + e.minutes * 60000).toISOString() });
    }
    return out;
  }).sort((a, b) => new Date(a.start) - new Date(b.start));
}
function add({ title, date, time, minutes = 30, where = '', repeat = '', meeting = false }) {
  title = String(title || '').trim();
  if (!title || title.length > 120) throw new Error('--title is needed, 120 characters at most');
  const day = /^\d{4}-\d{2}-\d{2}$/.test(date || '') ? new Date(date + 'T12:00:00') : null;
  if (!day || isNaN(day) || isoDay(day) !== date) throw new Error('--date must be a real day like 2027-01-05');
  if (time && !/^([01]\d|2[0-3]):[0-5]\d$/.test(time)) throw new Error('--time must be 24-hour, like 14:30. Leave it out for all day');
  minutes = Number(minutes); if (!Number.isInteger(minutes) || minutes < 5 || minutes > 1440) throw new Error('--minutes must be 5 to 1440');
  if (repeat && (!REPEATS[repeat] || !time)) throw new Error('--repeat can be weekdays or daily, and needs --time');
  if (meeting && !time) throw new Error('--meeting needs --time');
  const next = new Date(day); next.setDate(next.getDate() + 1);
  const start = time ? new Date(`${date}T${time}:00`) : null;
  const e = { id: crypto.randomBytes(3).toString('hex'), title, allDay: !time, start: time ? start.toISOString() : date, end: time ? new Date(+start + minutes * 60000).toISOString() : isoDay(next), where: String(where).slice(0, 120), meeting: !!meeting, ...(repeat ? { repeat, date, time, minutes } : {}) };
  const same = saved().find(x => x.title.toLowerCase() === title.toLowerCase() && (repeat ? x.repeat === repeat && x.time === time : x.start === e.start));
  if (same) return { ...same, already: true };
  append(e); return e;
}
function remove(id) {
  const [base, date] = String(id).split('@');
  if (date) { if (!list().some(e => e.id === id)) return false; append({ skip: base, date }); return true; }
  if (!saved().some(e => e.id === id)) return false;
  append({ remove: id }); return true;
}

if (require.main === module) {
  const [cmd, ...rest] = process.argv.slice(2), a = {};
  for (let i = 0; i < rest.length; i++) if (rest[i].startsWith('--')) a[rest[i].slice(2)] = rest[i + 1] && !rest[i + 1].startsWith('--') ? rest[++i] : true;
  const line = e => `${e.id}  ${e.repeat ? e.repeat + ' ' + e.time : e.allDay ? e.start + ' all day' : new Date(e.start).toLocaleString('en-US')}  ${e.title}${e.meeting ? '  (meeting)' : ''}`;
  try {
    if (cmd === 'add') { const e = add(a); console.log((e.already ? 'Already there: ' : 'Added: ') + line(e)); }
    else if (cmd === 'list') console.log(saved().map(line).join('\n') || 'Nothing added yet.');
    else if (cmd === 'remove') { if (!remove(rest[0])) throw new Error('No entry with that id. Run: node events.js list'); console.log('Removed ' + rest[0]); }
    else { console.log('node events.js add --title "Call Sam" --date 2027-01-05 [--time 14:30] [--minutes 30] [--where "Room 2"] [--repeat weekdays|daily] [--meeting]\nnode events.js list\nnode events.js remove <id>'); process.exit(cmd ? 2 : 0); }
  } catch (e) { console.error(e.message); process.exit(2); }
}
module.exports = { add, list, remove };
