import type { Task } from './queue';

/**
 * The Tasks window's smart lists, read off the deadline, so nothing new is stored and old tasks need no
 * migration. The Mac's TaskList.swift and DuePreset.
 */
export type ListId = 'inbox' | 'today' | 'upcoming' | 'completed';
export const LISTS: { id: ListId; title: string }[] = [
  { id: 'inbox', title: 'Inbox' },
  { id: 'today', title: 'Today' },
  { id: 'upcoming', title: 'Upcoming' },
  { id: 'completed', title: 'Completed' },
];

const DAY = 86_400_000;
export const startOfDay = (ms: number) => {
  const d = new Date(ms);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
};
export const startOfTomorrow = (now: number) => {
  const d = new Date(startOfDay(now));
  d.setDate(d.getDate() + 1);
  return d.getTime();
};
const atHour = (ms: number, hour: number, minute = 0) => {
  const d = new Date(ms);
  d.setHours(hour, minute, 0, 0);
  return d.getTime();
};

/** Overdue tasks stay in Today rather than vanishing into the past. */
export function listOf(t: Pick<Task, 'deadline' | 'completedAt'>, now: number): ListId {
  if (t.completedAt !== null) return 'completed';
  if (t.deadline === null) return 'inbox';
  return t.deadline < startOfTomorrow(now) ? 'today' : 'upcoming';
}

export interface Group {
  id: string;
  title: string | null;
  tasks: Task[];
}

/** Splits one list's tasks, already in display order, into headed sections. */
export function groups(tasks: Task[], list: ListId, now: number): Group[] {
  if (list === 'inbox' || list === 'completed') return tasks.length ? [{ id: list, title: null, tasks }] : [];
  if (list === 'today') {
    const overdue = tasks.filter((t) => t.deadline !== null && t.deadline < now);
    const rest = tasks.filter((t) => !(t.deadline !== null && t.deadline < now));
    // A lone "Today" heading under a "Today" title is noise.
    return [
      { id: 'overdue', title: 'Overdue', tasks: overdue },
      { id: 'today', title: overdue.length ? 'Today' : null, tasks: rest },
    ].filter((g) => g.tasks.length);
  }
  const byDay = new Map<number, Task[]>();
  for (const t of tasks) {
    const day = startOfDay(t.deadline ?? now);
    byDay.set(day, [...(byDay.get(day) ?? []), t]);
  }
  return [...byDay.entries()].sort(([a], [b]) => a - b).map(([day, tasks]) => ({ id: String(day), title: dayTitle(day, now), tasks }));
}

export function dayTitle(day: number, now: number) {
  const start = startOfDay(day);
  if (start === startOfDay(now)) return 'Today';
  if (start === startOfTomorrow(now)) return 'Tomorrow';
  return new Date(day).toLocaleDateString(undefined, { weekday: 'short', day: 'numeric', month: 'short' });
}

const time = (ms: number, hour24: boolean) => new Date(ms).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit', hour12: !hour24 });

/** What a due-date chip says: just the time today, the day otherwise. */
export function shortLabel(ms: number, now: number, hour24 = false) {
  const start = startOfDay(ms);
  if (start === startOfDay(now)) return time(ms, hour24);
  if (start === startOfTomorrow(now)) return `Tomorrow ${time(ms, hour24)}`;
  return dayTitle(ms, now);
}

/** One-click due dates in the add bar and a task's due menu. */
export type Preset = 'laterToday' | 'tomorrow' | 'nextWeek';
export const PRESETS: { id: Preset; title: string }[] = [
  { id: 'laterToday', title: 'Later today' },
  { id: 'tomorrow', title: 'Tomorrow' },
  { id: 'nextWeek', title: 'Next week' },
];

export function presetDate(p: Preset, now: number) {
  if (p === 'laterToday') {
    // 6 pm while it's at least an hour away, then the next whole hour, but never past midnight: a task
    // added from Today must land in Today.
    const evening = atHour(now, 18);
    const hour = Math.ceil(now / 3_600_000) * 3_600_000;
    const next = hour - now < 30 * 60_000 ? hour + 3_600_000 : hour;
    return Math.min(evening - now >= 3_600_000 ? evening : next, startOfTomorrow(now) - 60_000);
  }
  if (p === 'tomorrow') return atHour(startOfTomorrow(now), 9);
  // The Monday after tomorrow at 9, so on a Sunday this isn't just Tomorrow again.
  const d = new Date(startOfDay(now) + 2 * DAY + 12 * 3_600_000);
  while (d.getDay() !== 1) d.setDate(d.getDate() + 1);
  return atHour(d.getTime(), 9);
}

/** Where a task lands when it's added to, or dropped on, a list. Null is no deadline. */
export function deadlineFor(list: Exclude<ListId, 'completed'>, now: number): number | null {
  return list === 'inbox' ? null : list === 'today' ? presetDate('laterToday', now) : presetDate('tomorrow', now);
}

/** Today's tally: finished today against that plus what's still due today or overdue. */
export function todayProgress(tasks: Task[], now: number) {
  const today = startOfDay(now);
  const done = tasks.filter((t) => t.completedAt !== null && startOfDay(t.completedAt) === today).length;
  const left = tasks.filter((t) => listOf(t, now) === 'today').length;
  return { done, total: done + left };
}

/** The first web link in a task's notes, for the row's link button. */
export const firstUrl = (text: string | undefined) => text?.match(/https?:\/\/[^\s<>"')\]]+/i)?.[0] ?? null;

/** `!!` for high and `!` for medium, beside the title, so priority isn't color alone. */
export const MARKS = { high: '!!', medium: '!', low: '' } as const;
