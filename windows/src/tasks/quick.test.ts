import { describe, expect, it } from 'vitest';
import { parseQuick } from './quick';
import { deadlineFor, groups, listOf, presetDate, todayProgress, firstUrl } from './lists';
import type { Task } from './queue';

// Wednesday 2 December 2026, 10:00 local.
const NOW = new Date(2026, 11, 2, 10, 0).getTime();
const at = (m: number, d: number, h: number, min = 0, y = 2026) => new Date(y, m, d, h, min).getTime();

describe('parseQuick', () => {
  it('reads a day, a time and a priority', () => {
    expect(parseQuick('call bank tomorrow 5pm !!!', NOW)).toMatchObject({ title: 'call bank', deadline: at(11, 3, 17), priority: 'high' });
  });
  it('leaves plain text alone', () => {
    expect(parseQuick('buy milk', NOW)).toEqual({ title: 'buy milk', deadline: null, priority: null, dateText: null });
  });
  it('drops a word left dangling before the date', () => {
    expect(parseQuick('pay rent by friday', NOW)).toMatchObject({ title: 'pay rent', deadline: at(11, 4, 9) });
  });
  it('maps ! to low and !! to medium', () => {
    expect(parseQuick('a !', NOW).priority).toBe('low');
    expect(parseQuick('a !!', NOW).priority).toBe('medium');
  });
  it('reads 24-hour and bare times', () => {
    expect(parseQuick('standup at 17:30', NOW).deadline).toBe(at(11, 2, 17, 30));
    expect(parseQuick('call mom at 5', NOW).deadline).toBe(at(11, 2, 17));
  });
  it('puts a past time on tomorrow', () => {
    expect(parseQuick('gym 8am', NOW).deadline).toBe(at(11, 3, 8));
  });
  it('reads relative spans', () => {
    expect(parseQuick('stretch in 2 hours', NOW).deadline).toBe(NOW + 2 * 3_600_000);
    expect(parseQuick('renew in 3 days', NOW).deadline).toBe(at(11, 5, 9));
  });
  it('reads weekdays as the next one', () => {
    expect(parseQuick('review wednesday', NOW).deadline).toBe(at(11, 9, 9));
    expect(parseQuick('review this wednesday', NOW).deadline).toBe(presetDate('laterToday', NOW));
  });
  it('reads month dates, rolling past ones to next year', () => {
    expect(parseQuick('party dec 24 7pm', NOW).deadline).toBe(at(11, 24, 19));
    expect(parseQuick('taxes 15th march', NOW).deadline).toBe(at(2, 15, 9, 0, 2027));
    expect(parseQuick('old nov 1', NOW).deadline).toBe(at(10, 1, 9, 0, 2027));
  });
  it('reads tonight and parts of the day', () => {
    expect(parseQuick('movie tonight', NOW).deadline).toBe(at(11, 2, 20));
    expect(parseQuick('walk tomorrow morning', NOW).deadline).toBe(at(11, 3, 9));
    expect(parseQuick('lunch noon', NOW).deadline).toBe(at(11, 2, 12));
  });
  it('keeps words that only look like dates inside other words', () => {
    expect(parseQuick('fix monday.com sync', NOW).title).toBe('fix monday.com sync');
    expect(parseQuick('mayday drill', NOW).deadline).toBeNull();
  });
  it('can leave dates and priorities in the title', () => {
    expect(parseQuick('read tomorrow !!', NOW, { dates: false, priorities: false })).toMatchObject({ title: 'read tomorrow !!', deadline: null, priority: null });
  });
});

const task = (over: Partial<Task>): Task => ({ id: Math.random().toString(), title: 't', priority: 'medium', deadline: null, createdAt: 0, completedAt: null, ...over });

describe('lists', () => {
  it('files tasks by deadline', () => {
    expect(listOf(task({}), NOW)).toBe('inbox');
    expect(listOf(task({ deadline: at(11, 1, 9) }), NOW)).toBe('today');
    expect(listOf(task({ deadline: at(11, 2, 23) }), NOW)).toBe('today');
    expect(listOf(task({ deadline: at(11, 3, 0) }), NOW)).toBe('upcoming');
    expect(listOf(task({ completedAt: NOW }), NOW)).toBe('completed');
  });
  it('splits Today into Overdue and Today', () => {
    const g = groups([task({ deadline: at(11, 1, 9) }), task({ deadline: at(11, 2, 15) })], 'today', NOW);
    expect(g.map((x) => x.title)).toEqual(['Overdue', 'Today']);
    expect(groups([task({ deadline: at(11, 2, 15) })], 'today', NOW).map((x) => x.title)).toEqual([null]);
  });
  it('groups Upcoming by day', () => {
    const g = groups([task({ deadline: at(11, 5, 9) }), task({ deadline: at(11, 3, 9) }), task({ deadline: at(11, 3, 18) })], 'upcoming', NOW);
    expect(g.map((x) => x.tasks.length)).toEqual([2, 1]);
    expect(g[0]?.title).toBe('Tomorrow');
  });
  it('keeps Later today inside today', () => {
    const late = new Date(2026, 11, 2, 23, 40).getTime();
    expect(listOf(task({ deadline: presetDate('laterToday', late) }), late)).toBe('today');
    expect(presetDate('laterToday', NOW)).toBe(at(11, 2, 18));
  });
  it('puts Next week on the Monday after tomorrow', () => {
    expect(presetDate('nextWeek', NOW)).toBe(at(11, 7, 9));
    const sunday = new Date(2026, 11, 6, 10).getTime();
    expect(presetDate('nextWeek', sunday)).toBe(at(11, 14, 9));
  });
  it('dates tasks added to a list', () => {
    expect(deadlineFor('inbox', NOW)).toBeNull();
    expect(listOf(task({ deadline: deadlineFor('upcoming', NOW) }), NOW)).toBe('upcoming');
  });
  it('counts today', () => {
    expect(todayProgress([task({ completedAt: NOW }), task({ deadline: at(11, 2, 15) }), task({})], NOW)).toEqual({ done: 1, total: 2 });
  });
  it('finds the first link in notes', () => {
    expect(firstUrl('see https://example.com/a?b=1) ok')).toBe('https://example.com/a?b=1');
    expect(firstUrl('none')).toBeNull();
  });
});
