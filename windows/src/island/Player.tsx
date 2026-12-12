import { useCallback, useRef, useState } from 'react';
import { OPEN_SPRING } from '../spring';
import { icons } from '../../../website/src/os/ControlCenter/icons';
import { useNow } from '../../../website/src/os/useNow';
import { media as send, report, setOutput, setVolume, useSystem, type Media } from '../native';
import { useSettings } from '../settings/store';
import { Cover } from './Closed';
import { clock } from './format';
import { Marquee } from './Marquee';
import { useCover, useLyric } from './queries';
import { useDismiss } from './useDismiss';

const modeIcon = (d: string, badge?: string) => (
  <svg viewBox="0 0 24 24" width="14" height="14" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
    <path d={d} />
    {badge && (
      <text x="12" y="15.5" fontSize="8" fontWeight="700" textAnchor="middle" fill="currentColor" stroke="none">
        {badge}
      </text>
    )}
  </svg>
);
const SHUFFLE = 'M16 3h5v5M4 20 21 3M21 16v5h-5M15 15l6 6M4 4l5 5';
const REPEAT = 'M17 1l4 4-4 4M3 11V9a4 4 0 0 1 4-4h14M7 23l-4-4 4-4M21 13v2a4 4 0 0 1-4 4H3';

// Windows' own step for the volume keys, doubled: a wheel notch should move it more than a key press.
const WHEEL_STEP = 0.04;
// How long a seek or a play/pause is shown before the player has to confirm it.
const OPTIMISTIC_MS = 2000;
// While dragging, a seek goes to the player at most this often: Spotify and browsers take a moment over
// each, and a seek per pointer move would queue up behind the pointer.
const LIVE_SEEK_MS = 120;
const clamp = (v: number) => Math.min(1, Math.max(0, v));

/** Players report a position now and then; the clock runs on from it between reports. */
function usePosition(m: Media | null, tick: number) {
  const now = useNow(m?.playing ? tick : 60_000).getTime();
  if (!m) return 0;
  const run = m.playing ? Math.max(0, (now - m.updatedAt) / 1000) : 0;
  return Math.min(m.duration || Infinity, m.position + run);
}

function Vinyl({ playing }: { playing: boolean }) {
  const cover = useCover();
  return (
    <span className={`vinyl${playing ? ' is-playing' : ''}`}>
      <span className="vinyl-disc">{cover ? <img src={cover} alt="" /> : <i className="cover-empty">♪</i>}</span>
      <i className="vinyl-arm" aria-hidden />
    </span>
  );
}

function Outputs() {
  const outputs = useSystem((s) => s.outputs);
  const [open, setOpen] = useState(false);
  const box = useRef<HTMLSpanElement>(null);
  useDismiss(open, box, useCallback(() => setOpen(false), []));

  if (outputs.length < 2) return null;
  return (
    <span className="popover-anchor is-end" ref={box}>
      <button className={`player-btn is-small${open ? ' is-on' : ''}`} aria-label="Sound output" aria-expanded={open} onClick={() => setOpen(!open)}>
        {icons.airplay}
      </button>
      {open && (
        <ul className="popover outputs-list" role="listbox" aria-label="Sound output">
          {outputs.map((o) => (
            <li key={o.id} role="option" aria-selected={o.default}>
              <button
                className={o.default ? 'is-current' : ''}
                onClick={() => {
                  setOutput(o.id).catch(report);
                  setOpen(false);
                }}
              >
                <span className="outputs-check" aria-hidden>
                  {o.default ? '✓' : ''}
                </span>
                <span className="outputs-name">{o.name}</span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </span>
  );
}

/** The output's volume, from the island: click for a slider, or scroll on the speaker. */
function Volume() {
  const volume = useSystem((s) => (s.muted ? 0 : s.volume));
  const [open, setOpen] = useState(false);
  // What the user last set, held until Windows reports it back, so a drag or a fast scroll doesn't stutter.
  const [held, setHeld] = useState<{ level: number; id: number } | null>(null);
  const box = useRef<HTMLSpanElement>(null);
  useDismiss(open, box, useCallback(() => setOpen(false), []));
  const level = held?.level ?? volume;

  const set = (next: number) => {
    const v = Math.round(clamp(next) * 100) / 100;
    const id = performance.now();
    setHeld({ level: v, id });
    setTimeout(() => setHeld((h) => (h?.id === id ? null : h)), 600);
    setVolume(v).catch(report);
  };
  // The island's own scroll gestures open and close it; over the speaker the wheel is the volume's.
  const wheel = (e: React.WheelEvent) => {
    e.stopPropagation();
    const by = Math.abs(e.deltaY) >= Math.abs(e.deltaX) ? -e.deltaY : e.deltaX;
    if (by) set(level + Math.sign(by) * WHEEL_STEP);
  };

  return (
    <span className="popover-anchor" ref={box} onWheel={wheel}>
      <button className={`player-btn is-small${open ? ' is-on' : ''}`} aria-label={`Volume ${Math.round(level * 100)}%`} aria-expanded={open} onClick={() => setOpen(!open)}>
        {level === 0 ? icons.speaker : icons.speakerLoud}
      </button>
      {open && (
        <span className="popover volume-pop">
          <input
            className="volume-slider"
            type="range"
            min={0}
            max={1}
            step={0.01}
            value={level}
            aria-label="Volume"
            style={{ '--p': `${level * 100}%` } as React.CSSProperties}
            onChange={(e) => set(e.target.valueAsNumber)}
          />
          <output>{Math.round(level * 100)}</output>
        </span>
      )}
    </span>
  );
}

export function Player() {
  const m = useSystem((s) => s.media);
  const vinyl = useSettings((s) => s.vinyl);
  const liveScrub = useSettings((s) => s.liveScrub);
  // A lyric line can come in up to a tick late, so it ticks faster while lyrics show, as the Mac's 0.25 s.
  const position = usePosition(m, useSettings((s) => s.lyrics) ? 250 : 500);
  const [drag, setDrag] = useState<number | null>(null);
  // Players take a moment to report a seek or a play/pause back. Until they do, the island shows what was
  // asked for, instead of jumping back to the old position or the old button for half a second.
  const [seeked, setSeeked] = useState<{ seconds: number; at: number; id: number } | null>(null);
  const [toggled, setToggled] = useState<{ playing: boolean; was: boolean; id: number } | null>(null);
  const lastSeek = useRef<{ at: number; seconds: number }>({ at: 0, seconds: -1 });
  const shown = drag ?? (m && seeked && seeked.at === m.updatedAt ? seeked.seconds : position);
  // The lyric follows the timeline as it's dragged, so it jumps with the song instead of snapping back.
  const lyric = useLyric(shown);
  const run = (action: Parameters<typeof send>[0]) => send(action).catch(report);

  if (!m) {
    return (
      <div className="player is-empty">
        <Cover size={118} />
        <div className="player-main">
          <div className="player-title">Nothing playing</div>
          <div className="player-artist">Play something in Spotify, a browser or Media Player.</div>
        </div>
      </div>
    );
  }

  const playing = toggled && toggled.was === m.playing ? toggled.playing : m.playing;
  const seekTo = (seconds: number) => {
    const id = performance.now();
    lastSeek.current = { at: id, seconds };
    setSeeked({ seconds, at: m.updatedAt, id });
    setTimeout(() => setSeeked((s) => (s?.id === id ? null : s)), OPTIMISTIC_MS);
    run({ kind: 'seek', seconds });
  };
  const scrub = (seconds: number) => {
    setDrag(seconds);
    if (liveScrub && m.canSeek && performance.now() - lastSeek.current.at >= LIVE_SEEK_MS) seekTo(seconds);
  };
  const seek = () => {
    if (drag === null) return;
    // Live scrubbing already sent this spot; sending it again would make some players stutter.
    if (drag !== lastSeek.current.seconds) seekTo(drag);
    setDrag(null);
  };
  const toggle = () => {
    const id = performance.now();
    setToggled({ playing: !playing, was: m.playing, id });
    setTimeout(() => setToggled((t) => (t?.id === id ? null : t)), OPTIMISTIC_MS);
    run({ kind: 'toggle' });
  };
  return (
    <div className="player">
      {vinyl ? <Vinyl playing={playing} /> : <Cover size={118} />}
      <div className="player-main">
        <Marquee className="player-title">{m.title || 'Unknown title'}</Marquee>
        <div className="player-artist">{m.artist || m.album || '\u00a0'}</div>
        {lyric !== null && <div className={`player-lyric${playing ? '' : ' is-paused'}`}>{lyric}</div>}
        {m.duration > 0 && (
          <>
            <input
              className={`player-scrub${drag !== null ? ' is-dragging' : ''}`}
              type="range"
              min={0}
              max={m.duration}
              step={0.5}
              value={Math.min(shown, m.duration)}
              disabled={!m.canSeek}
              aria-label="Track position"
              style={{ '--p': `${Math.min(100, (shown / m.duration) * 100)}%`, '--spring-ms': `${OPEN_SPRING.ms}ms`, '--spring': OPEN_SPRING.easing } as React.CSSProperties}
              onChange={(e) => scrub(e.target.valueAsNumber)}
              onPointerUp={seek}
              onPointerCancel={seek}
              onKeyUp={seek}
            />
            <div className="player-times">
              <span>{clock(shown)}</span>
              {/* Between the times, where they fit beside a calendar; only for players that offer them. */}
              <span className="player-modes">
                {m.shuffle !== null && (
                  <button className={`player-mode${m.shuffle ? ' is-on' : ''}`} aria-label="Shuffle" aria-pressed={m.shuffle} onClick={() => run({ kind: 'shuffle' })}>
                    {modeIcon(SHUFFLE)}
                  </button>
                )}
                {m.repeat !== null && (
                  <button
                    className={`player-mode${m.repeat !== 'none' ? ' is-on' : ''}`}
                    aria-label={m.repeat === 'track' ? 'Repeat one' : m.repeat === 'list' ? 'Repeat all' : 'Repeat off'}
                    onClick={() => run({ kind: 'repeat' })}
                  >
                    {modeIcon(REPEAT, m.repeat === 'track' ? '1' : undefined)}
                  </button>
                )}
              </span>
              <span>{clock(m.duration)}</span>
            </div>
          </>
        )}
        {/* Three columns, so the volume and output buttons never sit on top of the transport, however narrow. */}
        <div className="player-controls">
          <span className="player-side">
            <Volume />
          </span>
          <span className="player-transport">
            <button className="player-btn" aria-label="Previous track" onClick={() => run({ kind: 'previous' })}>
              {icons.prev}
            </button>
            <button className="player-btn is-big" aria-label={playing ? 'Pause' : 'Play'} onClick={toggle}>
              {playing ? icons.pause : icons.play}
            </button>
            <button className="player-btn" aria-label="Next track" onClick={() => run({ kind: 'next' })}>
              {icons.next}
            </button>
          </span>
          <span className="player-side is-end">
            <Outputs />
          </span>
        </div>
      </div>
    </div>
  );
}
