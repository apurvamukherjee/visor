import type { Priority } from './queue';
import { presetDate, startOfDay, startOfTomorrow } from './lists';

/**
 * What the add bar reads out of typed text: "call bank tomorrow 5pm !!!" is "call bank", due tomorrow at
 * 5 pm, high priority. The Mac reads dates with NSDataDetector; Windows has nothing like it in a webview,
 * so this knows the everyday English ways of saying a day and a time.
 */
export interface QuickEntry {
  title: string;
  deadline: number | null;
  priority: Priority | null;
  /** The words read as the date and the priority, for the bar's preview chips. */
  dateText: string | null;
}

const WEEKDAYS = ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday'];
// Three-letter names only where they aren't everyday words: "sat" and "sun" are.
const SHORT_DAYS: Record<string, number> = { mon: 1, tue: 2, tues: 2, wed: 3, thu: 4, thur: 4, thurs: 4, fri: 5 };
const MONTHS = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const MONTH = '(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';
const ORDINAL = '(\\d{1,2})(?:st|nd|rd|th)?';
const LEAD = '(?:(?:on|by|due|before|at|for)\\s+)?';

const DAY_PATTERN = new RegExp(
  `(?:^|\\s)(${LEAD}(?:` +
    [
      'day after tomorrow',
      'today',
      'tonight',
      'tomorrow',
      'tmrw',
      'tmr',
      'next week',
      `(?:next |this )?(?:${WEEKDAYS.join('|')}|${Object.keys(SHORT_DAYS).join('|')})`,
      `${MONTH}\\s+${ORDINAL}`,
      `${ORDINAL}\\s+(?:of\\s+)?${MONTH}`,
      '\\d{4}-\\d{2}-\\d{2}',
      'in \\d+\\s*(?:minutes?|mins?|hours?|hrs?|h|days?|weeks?)',
    ].join('|') +
    `))(?=[\\s,!?]|\\.(?:\\s|$)|$)`,
  'i',
);

const TIME_PATTERN = new RegExp(
  `(?:^|\\s)(${LEAD}(?:` +
    [
      '\\d{1,2}(?::\\d{2})?\\s*(?:am|pm|a\\.m\\.|p\\.m\\.)',
      '\\d{1,2}:\\d{2}',
      '(?<=at\\s)\\d{1,2}',
      'noon',
      'midday',
      'midnight',
      '(?:in the |this )?(?:morning|afternoon|evening)',
    ].join('|') +
    `))(?=[\\s,!?]|\\.(?:\\s|$)|$)`,
  'i',
);

const PRIORITY_PATTERN = /(?:^|\s)(!{1,3})(?=\s|$)/;
const PRIORITIES: Priority[] = ['low', 'medium', 'high'];

// What a word for part of the day means, as the Mac's detector reads them.
const PART_OF_DAY: Record<string, [number, number]> = { noon: [12, 0], midday: [12, 0], midnight: [23, 59], morning: [9, 0], afternoon: [15, 0], evening: [18, 0] };

const DANGLING = new Set(['at', 'on', 'by', 'due', 'for', 'from', 'before']);
const stripLead = (s: string) =>
  s
    .replace(new RegExp(`^${LEAD}`, 'i'), '')
    .trim()
    .toLowerCase();

function addDays(ms: number, days: number) {
  const d = new Date(ms);
  d.setDate(d.getDate() + days);
  return d.getTime();
}

/** The day the words name, at midnight, or an exact moment for "in 2 hours". */
function readDay(words: string, now: number): { day: number } | { at: number } | null {
  const w = stripLead(words);
  const today = startOfDay(now);
  if (w === 'today' || w === 'tonight') return { day: today };
  if (w === 'tomorrow' || w === 'tmrw' || w === 'tmr') return { day: startOfTomorrow(now) };
  if (w === 'day after tomorrow') return { day: addDays(today, 2) };
  if (w === 'next week') return { at: presetDate('nextWeek', now) };
  const rel = /^in (\d+)\s*(\w+)$/.exec(w);
  if (rel?.[1] && rel[2]) {
    const n = Number(rel[1]);
    const unit = rel[2];
    if (unit.startsWith('m')) return { at: now + n * 60_000 };
    if (unit.startsWith('h')) return { at: now + n * 3_600_000 };
    if (unit.startsWith('d')) return { day: addDays(today, n) };
    return { day: addDays(today, 7 * n) };
  }
  const name = w.replace(/^(?:next|this) /, '');
  const weekday = WEEKDAYS.indexOf(name) >= 0 ? WEEKDAYS.indexOf(name) : SHORT_DAYS[name];
  if (weekday !== undefined) {
    // The next one after today: on a Friday, "friday" is a week away, as "this friday" is today.
    const ahead = (weekday - new Date(today).getDay() + 7) % 7 || (w.startsWith('this ') ? 0 : 7);
    return { day: addDays(today, ahead) };
  }
  const iso = /^(\d{4})-(\d{2})-(\d{2})$/.exec(w);
  if (iso) return { day: new Date(Number(iso[1]), Number(iso[2]) - 1, Number(iso[3])).getTime() };
  const md = new RegExp(`^${MONTH}\\s+${ORDINAL}$`).exec(w) ?? new RegExp(`^${ORDINAL}\\s+(?:of\\s+)?${MONTH}$`).exec(w);
  if (md) {
    const monthWord = /^\d/.test(md[1] ?? '') ? md[2] : md[1];
    const dayNumber = Number(/^\d/.test(md[1] ?? '') ? md[1] : md[2]);
    const month = MONTHS.indexOf((monthWord ?? '').slice(0, 3));
    if (month < 0 || dayNumber < 1 || dayNumber > 31) return null;
    const year = new Date(today).getFullYear();
    let day = new Date(year, month, dayNumber).getTime();
    // A date already gone this year means next year's.
    if (day < today) day = new Date(year + 1, month, dayNumber).getTime();
    return { day };
  }
  return null;
}

/** Hours and minutes from "5pm", "17:30", "at 5", "noon" or "evening". */
function readTime(words: string): [number, number] | null {
  const w = stripLead(words)
    .replace(/^(?:in the|this) /, '')
    .replace(/\./g, '');
  const part = PART_OF_DAY[w];
  if (part) return part;
  const m = /^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?$/.exec(w);
  if (!m) return null;
  let hour = Number(m[1]);
  const minute = Number(m[2] ?? 0);
  if (minute > 59) return null;
  if (m[3]) {
    if (hour < 1 || hour > 12) return null;
    hour = (hour % 12) + (m[3] === 'pm' ? 12 : 0);
  } else if (!m[2] && hour >= 1 && hour <= 7) {
    // "at 5" is in the afternoon; nobody means five in the morning without saying so.
    hour += 12;
  }
  return hour > 23 ? null : [hour, minute];
}

function remove(text: string, spans: [number, number][]) {
  let out = text;
  for (const [start, end] of [...spans].sort((a, b) => b[0] - a[0])) out = out.slice(0, start) + ' ' + out.slice(end);
  const words = out.split(/\s+/).filter(Boolean);
  // "pay rent by friday" → "pay rent", not "pay rent by".
  while (words.length > 1 && DANGLING.has((words.at(-1) ?? '').toLowerCase())) words.pop();
  return words.join(' ');
}

/**
 * Pass `dates: false` or `priorities: false` once one was picked by hand: then those words are the
 * user's, and stay in the title.
 */
export function parseQuick(text: string, now: number, { dates = true, priorities = true } = {}): QuickEntry {
  const spans: [number, number][] = [];
  let priority: Priority | null = null;
  const bang = priorities ? PRIORITY_PATTERN.exec(text) : null;
  if (bang?.[1]) {
    const start = bang.index + bang[0].length - bang[1].length;
    priority = PRIORITIES[bang[1].length - 1] ?? null;
    spans.push([start, start + bang[1].length]);
  }

  let deadline: number | null = null;
  const words: string[] = [];
  if (dates) {
    const dayMatch = DAY_PATTERN.exec(text);
    const timeMatch = TIME_PATTERN.exec(text);
    const span = (m: RegExpExecArray) => {
      const g = m[1] ?? '';
      const start = m.index + m[0].length - g.length;
      return [start, start + g.length] as [number, number];
    };
    const day = dayMatch?.[1] ? readDay(dayMatch[1], now) : null;
    const clock = timeMatch?.[1] ? readTime(timeMatch[1]) : null;
    if (day && dayMatch) {
      spans.push(span(dayMatch));
      words.push(stripLead(dayMatch[1] ?? ''));
    }
    // "in 2 hours" is already a moment; a time beside it would be a second, contradicting one.
    if (clock && timeMatch && !(day && 'at' in day)) {
      const s = span(timeMatch);
      if (!spans.some(([a, b]) => s[0] < b && a < s[1])) {
        spans.push(s);
        words.push(stripLead(timeMatch[1] ?? ''));
      }
    }
    const tonight = day && 'day' in day && /tonight/i.test(dayMatch?.[1] ?? '');
    const usedClock = clock && words.length > (day ? 1 : 0) ? clock : tonight ? ([20, 0] as [number, number]) : null;
    if (day && 'at' in day) deadline = day.at;
    else if (day) {
      if (usedClock) deadline = new Date(day.day).setHours(usedClock[0], usedClock[1], 0, 0);
      // A day without a time is due 9 am, or later today when 9 am has passed, so it isn't overdue on arrival.
      else deadline = day.day === startOfDay(now) ? presetDate('laterToday', now) : new Date(day.day).setHours(9, 0, 0, 0);
    } else if (usedClock) {
      // A time alone is the next one: "5pm" at 6 pm is tomorrow's.
      const todayAt = new Date(now).setHours(usedClock[0], usedClock[1], 0, 0);
      deadline = todayAt > now ? todayAt : new Date(startOfTomorrow(now)).setHours(usedClock[0], usedClock[1], 0, 0);
    }
  }

  return { title: remove(text, spans), deadline, priority, dateText: deadline === null ? null : words.join(' ') };
}
