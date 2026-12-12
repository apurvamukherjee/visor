import { useState } from 'react';
import { useNow } from '../../../website/src/os/useNow';
import { openTarget, report, showSettings, useSystem } from '../native';
import { OPEN_SPRING } from '../spring';
import { useSettings } from '../settings/store';
import { BatteryCell } from './Closed';
import { clock, duration, startsIn } from './format';
import { useMeeting, useUpdate } from './queries';
import { TIMER_PRESETS, useIsland, useShelf, type Tab } from './store';

const TABS: { id: Tab; label: string; path: string }[] = [
  { id: 'home', label: 'Home', path: 'M12 3l9 8h-3v9h-5v-6h-2v6H6v-9H3z' },
  { id: 'shelf', label: 'Shelf', path: 'M4 13l2-8h12l2 8v6H4zm2.3 0H9a3 3 0 0 0 6 0h2.7l-1.4-6H7.7z' },
  { id: 'dev', label: 'Dev', path: 'M8.6 6.2 2.8 12l5.8 5.8 1.4-1.4L5.6 12l4.4-4.4zm6.8 0L14 7.6l4.4 4.4-4.4 4.4 1.4 1.4 5.8-5.8z' },
];

const glyph = (d: string) => (
  <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
    <path d={d} />
  </svg>
);
const timerIcon = glyph('M12 8v5l3 2M9 2h6M12 22a9 9 0 1 0 0-18 9 9 0 0 0 0 18z');
const calendarIcon = glyph('M4 6h16v14H4zM4 10h16M8 3v4M16 3v4');
const checklistIcon = glyph('M11 6h9M11 12h9M11 18h9M4 6l1.5 1.5L8 5M4 12l1.5 1.5L8 11M4 18l1.5 1.5L8 17');
const cameraIcon = glyph('M15 10l5-3v10l-5-3zM3 7h12v10H3z');
const gearIcon = glyph(
  'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-2.9 1.2V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-2.9-1.2l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1A1.7 1.7 0 0 0 3 15H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.2-2.9l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1A1.7 1.7 0 0 0 9 3.1V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 2.9 1.2l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0 1.2 2.9h.1a2 2 0 1 1 0 4z',
);

function Timer() {
  const timerEnd = useIsland((s) => s.timerEnd);
  const { startTimer, stopTimer, addMinute } = useIsland();
  const ringing = useIsland((s) => s.ringing);
  const startedAt = useIsland((s) => s.timerStart);
  const now = useNow(timerEnd ? 500 : 60_000).getTime();
  const [choosing, setChoosing] = useState(false);

  if (timerEnd) {
    const s = Math.ceil(Math.max(0, timerEnd - now) / 1000);
    const total = Math.max(1, Math.round((timerEnd - (startedAt ?? timerEnd)) / 1000));
    // +1 min is how a timer gets any length: the island can't take typing, so there's no field for minutes.
    return (
      <span className="timer-presets">
        {!ringing && (
          <button aria-label="Add a minute" onClick={addMinute}>
            +1m
          </button>
        )}
        <button
          className={`header-pill is-timer${ringing ? ' is-ringing' : ''}`}
          aria-label={ringing ? 'Timer done, dismiss' : `Stop the timer, ${clock(s)} left`}
          style={{ '--done': `${ringing ? 100 : Math.min(100, (1 - s / total) * 100)}%` } as React.CSSProperties}
          onClick={stopTimer}
        >
          <span>{ringing ? 'Done' : clock(s)}</span> ✕
        </button>
      </span>
    );
  }
  if (choosing) {
    return (
      <span className="timer-presets" role="group" aria-label="Start a timer">
        {TIMER_PRESETS.map((m) => (
          <button
            key={m}
            onClick={() => {
              startTimer(m);
              setChoosing(false);
            }}
          >
            {m < 60 ? `${m}m` : '1h'}
          </button>
        ))}
        <button aria-label="Cancel" onClick={() => setChoosing(false)}>
          ✕
        </button>
      </span>
    );
  }
  return (
    <button className="header-btn" aria-label="Timer" onClick={() => setChoosing(true)}>
      {timerIcon}
    </button>
  );
}

export function Header() {
  const tab = useIsland((s) => s.tab);
  const setTab = useIsland((s) => s.setTab);
  const toggleMirror = useIsland((s) => s.toggleMirror);
  const mirror = useIsland((s) => s.mirror);
  const showTimer = useSettings((s) => s.showTimer);
  const showMirror = useSettings((s) => s.showMirror);
  const bothPanels = useSettings((s) => s.showCalendar && s.showTasks);
  const homePanel = useSettings((s) => s.homePanel);
  const setSettings = useSettings((s) => s.set);
  const showBattery = useSettings((s) => s.showBattery);
  const battery = useSystem((s) => s.battery);
  const meeting = useMeeting();
  const now = useNow(15_000).getTime();
  const update = useUpdate().data;
  const devTab = useSettings((s) => s.devTab);
  const tabs = TABS.filter((t) => t.id !== 'dev' || devTab);
  // How much is on the shelf, so it's found without opening it; pinned notes count too.
  const shelved = useShelf((s) => s.files.length + s.notes.length);

  return (
    <div className="island-header">
      <div
        className="island-tabs"
        role="tablist"
        style={{ '--tab': Math.max(0, tabs.findIndex((t) => t.id === tab)), '--spring-ms': `${OPEN_SPRING.ms}ms`, '--spring': OPEN_SPRING.easing } as React.CSSProperties}
      >
        {/* One pill that slides between tabs on the notch's own spring, as Windows 11's selection does. */}
        <i className="tab-pill" aria-hidden />
        {tabs.map((t) => (
          <button
            key={t.id}
            role="tab"
            aria-selected={tab === t.id}
            aria-label={t.id === 'shelf' && shelved ? `Shelf, ${shelved} item${shelved === 1 ? '' : 's'}` : t.label}
            title={t.label}
            className="island-tab"
            onClick={() => setTab(t.id)}
          >
            <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden>
              <path d={t.path} />
            </svg>
            {t.id === 'shelf' && shelved > 0 && (
              // Keyed by the count, so the badge pops again each time something lands.
              <span key={shelved} className="tab-badge" aria-hidden>
                {shelved}
              </span>
            )}
          </button>
        ))}
      </div>
      <div className="island-header-right">
        {meeting?.call && (
          <button className="header-pill is-join" title={`Join ${meeting.title}`} onClick={() => meeting.call && openTarget(meeting.call.url).catch(report)}>
            Join {meeting.call.app} <small>{startsIn(meeting.start.getTime(), now)}</small>
          </button>
        )}
        {showTimer && <Timer />}
        {/* The icon is where a press goes: the checklist from the calendar, the calendar from tasks. */}
        {bothPanels && (
          <button
            className={`header-btn${homePanel === 'tasks' ? ' is-on' : ''}`}
            aria-label="Tasks"
            aria-pressed={homePanel === 'tasks'}
            onClick={() => setSettings({ homePanel: homePanel === 'tasks' ? 'calendar' : 'tasks' })}
          >
            {homePanel === 'tasks' ? calendarIcon : checklistIcon}
          </button>
        )}
        {showMirror && (
          <button className={`header-btn${mirror ? ' is-on' : ''}`} aria-label="Mirror" aria-pressed={mirror} onClick={toggleMirror}>
            {cameraIcon}
          </button>
        )}
        <button className={`header-btn${update ? ' has-update' : ''}`} aria-label={update ? `Settings, Visor ${update.version} is out` : 'Settings'} onClick={() => showSettings().catch(report)}>
          {gearIcon}
        </button>
        {showBattery && battery && (
          <span className="header-battery" title={battery.remaining != null && !battery.plugged ? `${duration(battery.remaining)} left` : undefined}>
            <BatteryCell level={battery.level} charging={battery.charging} saver={battery.saver} />
          </span>
        )}
      </div>
    </div>
  );
}
