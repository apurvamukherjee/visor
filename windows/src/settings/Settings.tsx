import { useEffect, useRef, useState, type ReactNode } from 'react';
import { useQuery } from '@tanstack/react-query';
import { getVersion } from '@tauri-apps/api/app';
import { links } from '../../../website/src/links';
import { useUpdate } from '../island/queries';
import { openTarget, report, showLog, showTasks, useSystem } from '../native';
import { Developer } from './Developer';
import { search } from './search';
import icon from '../../src-tauri/icons/128x128.png';
import { SidebarPill } from './SidebarPill';
import { useSettings, type CallPause, type HudControls, type PaneId, type SettingsValues, type VisualizerStyle } from './store';
import './Settings.css';

type Flag = { [K in keyof SettingsValues]: SettingsValues[K] extends boolean ? K : never }[keyof SettingsValues];

const glyph = (d: string) => (
  <svg viewBox="0 0 24 24" aria-hidden>
    <path d={d} />
  </svg>
);

// Colors from macOS System Settings' sidebar tiles, so each pane reads at a glance.
const panes: Record<PaneId, { title: string; blurb: string; color: string; icon: ReactNode }> = {
  general: { title: 'General', blurb: 'How the island opens, hides and starts.', color: '#8e8e93', icon: glyph('M4 7h10M18 7h2M4 17h2M10 17h10M14 4v6M6 14v6') },
  music: { title: 'Music', blurb: 'Whatever is playing in the Windows media flyout.', color: '#ff2d55', icon: glyph('M9 18V5l11-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zM20 16a3 3 0 1 1-6 0 3 3 0 0 1 6 0z') },
  calendar: { title: 'Calendar', blurb: 'Your day and your next call, from any ICS link.', color: '#ff3b30', icon: glyph('M4 6h16v14H4zM4 10h16M8 3v4M16 3v4') },
  shelf: { title: 'Shelf', blurb: 'Files you drop on the island, kept until you drag them out.', color: '#0a84ff', icon: glyph('M4 13l2-8h12l2 8v6H4zM4 13h5a3 3 0 0 0 6 0h5') },
  extras: { title: 'Extras', blurb: 'Small things that make the island feel alive.', color: '#bf5af2', icon: glyph('M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z') },
  developer: { title: 'Developer', blurb: 'Builds, coding agents and local servers in the island.', color: '#30d158', icon: glyph('M8 6l-6 6 6 6M16 6l6 6-6 6') },
  about: { title: 'About', blurb: 'Version, updates and where Visor lives.', color: '#636366', icon: glyph('M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 11v5M12 8h.01') },
};
const order = Object.keys(panes) as PaneId[];

function Toggle({ flag, label, hint, disabled }: { flag: Flag; label: string; hint?: string; disabled?: boolean }) {
  const value = useSettings((s) => s[flag]);
  const set = useSettings((s) => s.set);
  return (
    <label id={`setting-${flag}`} className={`row${disabled ? ' is-disabled' : ''}`}>
      <span className="row-text">
        {label}
        {hint && <small>{hint}</small>}
      </span>
      <input type="checkbox" role="switch" className="switch" checked={value} disabled={disabled} onChange={(e) => set({ [flag]: e.target.checked })} />
    </label>
  );
}

export function Group({ title, children }: { title?: string; children: ReactNode }) {
  return (
    <section className="group">
      {title && <h3>{title}</h3>}
      <div className="group-card">{children}</div>
    </section>
  );
}

function General() {
  const { hoverOpen, hoverDelay, replaceHud, hudControls, set } = useSettings();
  return (
    <>
      <Group title="Island">
        <Toggle flag="hoverOpen" label="Open on hover" hint="Otherwise click it, scroll down on it, or press Ctrl+Alt+Space." />
        <label id="setting-hoverDelay" className={`row${hoverOpen ? '' : ' is-disabled'}`}>
          <span className="row-text">
            Hover delay
            <small>How long the pointer rests before the island opens.</small>
          </span>
          <span className="range">
            <input
              type="range"
              min={0}
              max={1}
              step={0.1}
              value={hoverDelay}
              disabled={!hoverOpen}
              style={{ '--p': `${hoverDelay * 100}%` } as React.CSSProperties}
              onChange={(e) => set({ hoverDelay: e.target.valueAsNumber })}
            />
            <output>{hoverDelay.toFixed(1)}s</output>
          </span>
        </label>
        <Toggle flag="hideInFullscreen" label="Hide during full-screen apps" hint="Steps aside for games and videos, on that monitor only." />
        <Toggle flag="showBattery" label="Battery in the open island" />
      </Group>
      <Group title="System">
        <Toggle flag="launchAtLogin" label="Start at sign-in" />
        <Toggle flag="replaceHud" label="Volume and brightness in the island" hint="Shows them in the island instead of the Windows flyout." />
        <label id="setting-hudControls" className={`row${replaceHud ? '' : ' is-disabled'}`}>
          <span className="row-text">
            Controls
            <small>{hudControls === 'volume' ? 'Brightness keeps the Windows flyout.' : 'Windows still shows its own brightness flyout too: those keys are handled in firmware.'}</small>
          </span>
          <select value={hudControls} disabled={!replaceHud} onChange={(e) => set({ hudControls: e.target.value as HudControls })}>
            <option value="volume">Volume</option>
            <option value="brightness">Brightness</option>
            <option value="both">Both</option>
          </select>
        </label>
        <Toggle flag="hideFromCapture" label="Hide from screenshots and screen sharing" />
      </Group>
    </>
  );
}

function Music() {
  const { edgeGlow, edgeGlowStrength, callPause, set } = useSettings();
  return (
    <>
      <Group>
        <Toggle flag="sneakPeek" label="Sneak peek on song change" hint="The title slides out of the closed island for a moment." />
        <Toggle flag="vinyl" label="Vinyl record instead of cover" />
        <Toggle flag="lyrics" label="Show lyrics below artist name" hint="Synced to the song from LRCLIB, when it has it." />
        <Toggle flag="liveScrub" label="Play from where you drag the timeline" hint="The song moves as you drag, not only when you let go." />
      </Group>
      <Group title="Calls">
        <label id="setting-callPause" className="row">
          <span className="row-text">
            Pause music when the mic comes on
            <small>
              {callPause === 'calls'
                ? 'When Zoom, Teams, Slack, Discord or a browser takes the mic. It plays again a few seconds after the call.'
                : callPause === 'any'
                  ? 'Whenever any app takes the mic. It plays again a few seconds after.'
                  : 'Music keeps playing through calls.'}
            </small>
          </span>
          <select value={callPause} onChange={(e) => set({ callPause: e.target.value as CallPause })}>
            <option value="off">Off</option>
            <option value="calls">Calls only</option>
            <option value="any">Any app</option>
          </select>
        </label>
      </Group>
      <Group title="Edge glow">
        <Toggle flag="edgeGlow" label="Glow around the screen edge while music plays" hint="A line of light in the album's colours that thickens on the bass. Visor measures how loud the output is and keeps nothing." />
        <label className={`row${edgeGlow ? '' : ' is-disabled'}`}>
          <span className="row-text">Strength</span>
          <span className="range">
            <input
              type="range"
              min={0.4}
              max={2}
              step={0.1}
              value={edgeGlowStrength}
              disabled={!edgeGlow}
              style={{ '--p': `${((edgeGlowStrength - 0.4) / 1.6) * 100}%` } as React.CSSProperties}
              onChange={(e) => set({ edgeGlowStrength: e.target.valueAsNumber })}
            />
            <output>{edgeGlowStrength.toFixed(1)}×</output>
          </span>
        </label>
      </Group>
    </>
  );
}

const TASK_LEADS = [5, 15, 30, 60];
const MEETING_LEADS = [1, 2, 5, 10];
const MEETING_GRACES = [0, 5, 10, 15];

// Each saved edit refetches every feed, so a link is saved once typing pauses, not per keystroke.
const LINKS_SAVE_MS = 800;

function Calendar() {
  const { calendars, showCalendar, meetingAlerts, meetingLead, meetingGrace, taskAlerts, taskAlertLead, set } = useSettings();
  const save = useRef<ReturnType<typeof setTimeout>>(undefined);
  const saveNow = (value: string) => {
    clearTimeout(save.current);
    set({ calendars: value });
  };
  return (
    <>
      <Group>
        <Toggle flag="showCalendar" label="Calendar in the island" />
        <Toggle flag="meetingAlerts" label="Join button before video calls" hint="Zoom, Meet, Teams, Webex, Whereby and Slack links." />
        <label id="setting-meetingLead" className={`row${meetingAlerts ? '' : ' is-disabled'}`}>
          <span className="row-text">Show it before the call</span>
          <select value={meetingLead} disabled={!meetingAlerts} onChange={(e) => set({ meetingLead: Number(e.target.value) })}>
            {MEETING_LEADS.map((m) => (
              <option key={m} value={m}>
                {m} min
              </option>
            ))}
          </select>
        </label>
        <label id="setting-meetingGrace" className={`row${meetingAlerts ? '' : ' is-disabled'}`}>
          <span className="row-text">Keep it after the start</span>
          <select value={meetingGrace} disabled={!meetingAlerts} onChange={(e) => set({ meetingGrace: Number(e.target.value) })}>
            {MEETING_GRACES.map((m) => (
              <option key={m} value={m}>
                {m ? `${m} min` : 'Until it starts'}
              </option>
            ))}
          </select>
        </label>
        <Toggle flag="showWeather" label="Weather beside the calendar" hint={showCalendar ? 'Uses Windows location, rounded to about a kilometre. Needs Privacy & security › Location on.' : 'Turn on the calendar first.'} disabled={!showCalendar} />
      </Group>
      <Group title="Calendar links">
        <label id="setting-calendars" className="row row-stack">
          <span className="row-text">
            ICS links, one per line
            <small>Outlook: Settings › Calendar › Shared calendars › Publish. Google: a calendar's settings › Secret address in iCal format.</small>
          </span>
          <textarea
            rows={3}
            spellCheck={false}
            defaultValue={calendars}
            placeholder="https://…/calendar.ics"
            onChange={(e) => {
              const value = e.target.value;
              clearTimeout(save.current);
              save.current = setTimeout(() => saveNow(value), LINKS_SAVE_MS);
            }}
            onBlur={(e) => saveNow(e.target.value)}
          />
        </label>
      </Group>
      <Group title="Tasks">
        <Toggle flag="showTasks" label="Tasks in the island" hint="The top task, beside the player. With the calendar on too, a header button switches between them." />
        <Toggle flag="taskAlerts" label="Deadline alerts" hint="The closed island says when a task is due, with a chime." />
        <label id="setting-taskAlertLead" className={`row${taskAlerts ? '' : ' is-disabled'}`}>
          <span className="row-text">Alert before the deadline</span>
          <select value={taskAlertLead} disabled={!taskAlerts} onChange={(e) => set({ taskAlertLead: Number(e.target.value) })}>
            {TASK_LEADS.map((m) => (
              <option key={m} value={m}>
                {m < 60 ? `${m} min` : '1 hour'}
              </option>
            ))}
          </select>
        </label>
        <button className="row row-link" onClick={() => showTasks().catch(report)}>
          Open Tasks… <span aria-hidden>›</span>
        </button>
      </Group>
    </>
  );
}

function Shelf() {
  return (
    <Group>
      <Toggle flag="catchScreenshots" label="Put new screenshots on the shelf" hint="Anything saved to Pictures › Screenshots." />
      <Toggle flag="showDownloads" label="Download progress in the island" />
      <Toggle
        flag="clipboardHistory"
        label="Keep clipboard history"
        hint="Text and links you copy, on the shelf's Clipboard side, to copy again or pin. Kept in memory only; what password managers copy is skipped."
      />
    </Group>
  );
}

function Extras() {
  const { visualizer, set } = useSettings();
  return (
    <>
      <Group>
        <Toggle flag="showTimer" label="Timer" />
        <Toggle flag="showMirror" label="Mirror" hint="A camera preview, for a quick check before a call. Needs Privacy & security › Camera › desktop apps on." />
        <Toggle flag="deviceAnimation" label="3D model when headphones or a soundbar connect" hint="AirPods, OnePlus Buds, boAt Rockerz and JBL bars." />
      </Group>
      <Group title="Beta features">
        <label id="setting-visualizer" className="row">
          <span className="row-text">
            Visualizer style
            <small>What moves beside the closed island while music plays. Pet is a small creature that bobs along and naps when paused.</small>
          </span>
          <select value={visualizer} onChange={(e) => set({ visualizer: e.target.value as VisualizerStyle })}>
            <option value="bars">Bars</option>
            <option value="wave">Wave</option>
            <option value="dots">Dots</option>
            <option value="pet">Pet</option>
          </select>
        </label>
        <Toggle flag="copyText" label="Copy text from shelf images" hint="Select an image on the shelf and press Copy text. Read on your PC; nothing is uploaded." />
      </Group>
    </>
  );
}

function useVersion() {
  return useQuery({ queryKey: ['version'], queryFn: getVersion, staleTime: Infinity }).data;
}

function About() {
  const version = useVersion();
  const update = useUpdate();
  const open = (url: string) => openTarget(url).catch(report);
  return (
    <>
      <div className="about">
        <img src={icon} alt="" width={72} height={72} />
        <div>
          <h2>Visor for Windows</h2>
          <p>Version {version}</p>
        </div>
        {update.data ? (
          <button className="button is-primary" onClick={() => update.data && open(update.data.url)}>
            Download {update.data.version}
          </button>
        ) : (
          <button className="button" disabled={update.isFetching} onClick={() => void update.refetch()}>
            {update.isFetching ? 'Checking…' : update.isError ? 'Check failed, retry' : 'Check for updates'}
          </button>
        )}
      </div>
      <Group>
        <Toggle flag="checkForUpdates" label="Check for updates daily" />
      </Group>
      <Group>
        <button className="row row-link" onClick={() => open(links.changelog)}>
          What's new <span aria-hidden>›</span>
        </button>
        <button className="row row-link" onClick={() => open(links.newIssue)}>
          Report a problem <span aria-hidden>›</span>
        </button>
        <button className="row row-link" onClick={() => showLog().catch(report)}>
          Show log file <span aria-hidden>›</span>
        </button>
        <button className="row row-link" onClick={() => open(links.repo)}>
          Source on GitHub <span aria-hidden>›</span>
        </button>
      </Group>
    </>
  );
}

const bodies: Record<PaneId, () => ReactNode> = { general: General, music: Music, calendar: Calendar, shelf: Shelf, extras: Extras, developer: Developer, about: About };
// How long a found row stays lit.
const FOUND_MS = 1200;

/** Scrolls to the row search or a `visor://settings` link asked for, and lights it up for a moment. */
function useAnchor(pane: PaneId) {
  const anchor = useSettings((s) => s.settingsAnchor);
  useEffect(() => {
    if (!anchor) return;
    const row = document.getElementById(`setting-${anchor}`);
    useSettings.getState().set({ settingsAnchor: '' });
    if (!row) return;
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    row.scrollIntoView({ block: 'center', behavior: still ? 'auto' : 'smooth' });
    row.classList.add('is-found');
    const t = setTimeout(() => row.classList.remove('is-found'), FOUND_MS);
    return () => clearTimeout(t);
  }, [anchor, pane]);
}

function Welcome() {
  const set = useSettings((s) => s.set);
  return (
    <main className="welcome">
      <img src={icon} alt="" width={96} height={96} />
      <h1>Welcome to Visor</h1>
      <p>The island at the top of each screen shows what's playing, your volume, timers, calls and files.</p>
      <ul>
        <li>
          <b>Rest the pointer on it</b> to open it, move away to close.
        </li>
        <li>
          <b>Drop files on it</b> to keep them on the shelf.
        </li>
        <li>
          <b>Scroll sideways</b>, or Shift and scroll, on it to skip a song.
        </li>
        <li>
          <b>Ctrl+Alt+Space</b> opens it from anywhere.
        </li>
      </ul>
      <Group>
        <Toggle flag="launchAtLogin" label="Start Visor when you sign in" />
      </Group>
      <button className="button is-primary is-large" onClick={() => set({ onboarded: true })}>
        Get started
      </button>
    </main>
  );
}

export function Settings() {
  const onboarded = useSettings((s) => s.onboarded);
  const accent = useSystem((s) => s.accent);
  const hasUpdate = useUpdate().data != null;
  const version = useVersion();
  const id = useSettings((s) => s.settingsPane);
  const set = useSettings((s) => s.set);
  const pane = panes[id];
  const Body = bodies[id];
  const [query, setQuery] = useState('');
  const results = search(query);
  useAnchor(id);

  return (
    <div className="settings" style={{ '--accent': accent } as React.CSSProperties}>
      {!onboarded ? (
        <Welcome />
      ) : (
        <>
          <nav className="sidebar">
            <SidebarPill current={query ? null : id} />
            <div className="sidebar-app">
              <img src={icon} alt="" width={36} height={36} />
              <span>
                Visor
                <small>{version}</small>
              </span>
            </div>
            <input
              type="search"
              className="sidebar-search"
              placeholder="Search"
              aria-label="Search settings"
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              onKeyDown={(e) => {
                const first = results[0];
                if (e.key === 'Enter' && first) {
                  set({ settingsPane: first.pane, settingsAnchor: first.id });
                  setQuery('');
                }
                if (e.key === 'Escape') setQuery('');
              }}
            />
            {query &&
              (results.length ? (
                results.map((r) => (
                  <button
                    key={r.id}
                    className="sidebar-item sidebar-result"
                    onClick={() => {
                      set({ settingsPane: r.pane, settingsAnchor: r.id });
                      setQuery('');
                    }}
                  >
                    <span>
                      {r.title}
                      <small>{panes[r.pane].title}</small>
                    </span>
                  </button>
                ))
              ) : (
                <p className="sidebar-none">No settings match</p>
              ))}
            {!query && order.map((key) => (
              <button key={key} className="sidebar-item" aria-current={key === id ? 'page' : undefined} onClick={() => set({ settingsPane: key })}>
                <span className="tile" style={{ background: panes[key].color }}>
                  {panes[key].icon}
                </span>
                {panes[key].title}
                {key === 'about' && hasUpdate && <i className="sidebar-badge" aria-label="Update available" />}
              </button>
            ))}
          </nav>
          <main className="pane" key={id}>
            <header>
              <h1>{pane.title}</h1>
              <p>{pane.blurb}</p>
            </header>
            <Body />
          </main>
        </>
      )}
    </div>
  );
}
