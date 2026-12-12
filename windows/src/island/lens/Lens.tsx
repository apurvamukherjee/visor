import { useMemo, useRef, useState } from 'react';
import { create } from 'zustand';
import { useNow } from '../../../../website/src/os/useNow';
import { copyToClipboard, report } from '../../native';
import { containerPaths, count, foldable, lines, pretty, minified, scalarText, type JsonNode } from './json';
import { claimDate, countdown, LABEL, readLens, toHex, toHsl, toRgb, type HexColor, type Lens } from './lens';
import './Lens.css';

/** The lens card's height under the open shelf; Island.tsx grows by it. */
export const LENS_H = 168;
// A peek waits this long, so the pointer passing over a chip on its way elsewhere opens nothing.
const PEEK_MS = 220;
const UNPEEK_MS = 160;
// Past this many lines a document opens with its inner containers folded.
const FOLD_PAST = 40;

interface LensState {
  /** The copied text whose card shows, and whether a click keeps it there. */
  text: string | null;
  pinned: boolean;
  peek: (text: string) => void;
  unpeek: () => void;
  toggle: (text: string) => void;
  close: () => void;
}

let peekTimer: ReturnType<typeof setTimeout> | undefined;
export const useLens = create<LensState>()((set, get) => ({
  text: null,
  pinned: false,
  peek: (text) => {
    clearTimeout(peekTimer);
    if (get().pinned) return;
    peekTimer = setTimeout(() => set({ text, pinned: false }), get().text ? 0 : PEEK_MS);
  },
  unpeek: () => {
    clearTimeout(peekTimer);
    if (get().pinned) return;
    peekTimer = setTimeout(() => set({ text: null }), UNPEEK_MS);
  },
  toggle: (text) => {
    clearTimeout(peekTimer);
    set(get().pinned && get().text === text ? { text: null, pinned: false } : { text, pinned: true });
  },
  close: () => {
    clearTimeout(peekTimer);
    set({ text: null, pinned: false });
  },
}));

// Read once per text: a big document is parsed when its card is drawn, not on every render.
const cache = new Map<string, Lens | null>();
export function lensOf(text: string) {
  if (!cache.has(text)) {
    if (cache.size > 64) cache.clear();
    cache.set(text, readLens(text));
  }
  return cache.get(text) ?? null;
}

/** The chip on a clipboard card that names what the lens read; hover to peek, click to keep. */
export function LensChip({ text }: { text: string }) {
  const lens = lensOf(text);
  const { peek, unpeek, toggle } = useLens();
  const open = useLens((s) => s.text === text);
  if (!lens) return null;
  return (
    <button
      className={`lens-chip is-${lens.kind}${open ? ' is-open' : ''}`}
      aria-label={`Show the ${LABEL[lens.kind]} lens`}
      aria-expanded={open}
      onPointerEnter={() => peek(text)}
      onPointerLeave={unpeek}
      onClick={(e) => {
        e.stopPropagation();
        toggle(text);
      }}
    >
      {LABEL[lens.kind]}
    </button>
  );
}

function CopyButton({ title, value }: { title: string; value: string }) {
  const [copied, setCopied] = useState(false);
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);
  return (
    <button
      className={`lens-copy${copied ? ' is-copied' : ''}`}
      title={`Copy ${title.toLowerCase()}`}
      onClick={() =>
        copyToClipboard(value).then(() => {
          setCopied(true);
          clearTimeout(timer.current);
          timer.current = setTimeout(() => setCopied(false), 1200);
        }, report)
      }
    >
      <span aria-hidden>{copied ? '✓' : '⧉'}</span>
      {title}
    </button>
  );
}

function Header({ title, detail, children }: { title: string; detail: string; children?: React.ReactNode }) {
  const close = useLens((s) => s.close);
  const pinned = useLens((s) => s.pinned);
  return (
    <header className="lens-header">
      <b>{title}</b>
      <span>{detail}</span>
      <span className="lens-actions">
        {children}
        {pinned && (
          <button className="lens-close" aria-label="Close the lens" onClick={close}>
            ✕
          </button>
        )}
      </span>
    </header>
  );
}

function Value({ label, value }: { label: string; value: string }) {
  return (
    <div className="lens-value">
      <small>{label}</small>
      <span>{value}</span>
      <CopyButton title="Copy" value={value} />
    </div>
  );
}

const summary = (n: JsonNode) => (n.type === 'object' ? `${count(n)} keys` : `${count(n)} items`);

function JsonTree({ node }: { node: JsonNode }) {
  const [collapsed, setCollapsed] = useState(() => (lines(node).length > FOLD_PAST ? containerPaths(node, 2) : new Set<string>()));
  const shown = useMemo(() => lines(node, collapsed), [node, collapsed]);
  const fold = (path: string) =>
    setCollapsed((c) => {
      const next = new Set(c);
      if (!next.delete(path)) next.add(path);
      return next;
    });
  return (
    <ol className="lens-json lens-well">
      {shown.map((l) => {
        const c = l.content;
        const brace = (open: boolean) => (c.kind !== 'scalar' && c.object ? (open ? '{' : '}') : open ? '[' : ']');
        return (
          <li key={l.id} style={{ '--depth': l.depth } as React.CSSProperties}>
            {foldable(l) ? (
              <button className={`lens-fold${c.kind === 'folded' ? ' is-folded' : ''}`} aria-label={c.kind === 'folded' ? 'Unfold' : 'Fold'} onClick={() => fold(l.path)}>
                ▾
              </button>
            ) : (
              <i className="lens-fold" />
            )}
            {l.key !== null && (
              <>
                <span className="j-key">{scalarText({ type: 'string', value: l.key })}</span>
                <span className="j-punct">: </span>
              </>
            )}
            {c.kind === 'scalar' ? (
              <span className={`j-${c.node.type}`}>{scalarText(c.node)}</span>
            ) : c.kind === 'folded' ? (
              <span className="j-punct">
                {brace(true)}
                {c.count ? <em> {c.count} </em> : ''}
                {brace(false)}
              </span>
            ) : (
              <span className="j-punct">{brace(c.kind === 'open')}</span>
            )}
            {l.comma && <span className="j-punct">,</span>}
          </li>
        );
      })}
    </ol>
  );
}

const when = (d: Date) => d.toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'medium' });

function JwtLens({ lens }: { lens: Extract<Lens, { kind: 'jwt' }> }) {
  const now = useNow(1000).getTime();
  const exp = claimDate(lens.payload, 'exp');
  const iat = claimDate(lens.payload, 'iat');
  const nbf = claimDate(lens.payload, 'nbf');
  const expired = exp !== null && exp.getTime() < now;
  return (
    <>
      <Header title="JWT" detail={lens.signed ? 'Signature not checked' : 'Unsigned'}>
        <CopyButton title="Payload" value={pretty(lens.payload)} />
      </Header>
      <div className="lens-jwt">
        <div className="lens-jwt-times">
          {exp && (
            <span className={`lens-pill${expired ? ' is-bad' : ' is-good'}`}>
              {expired ? 'Expired' : 'Expires'} {countdown(exp, now)}
            </span>
          )}
          {nbf && nbf.getTime() > now && <span className="lens-pill">Valid {countdown(nbf, now)}</span>}
          {iat && <small>Issued {when(iat)}</small>}
        </div>
        <div className="lens-jwt-parts">
          <JsonTree node={lens.header} />
          <JsonTree node={lens.payload} />
        </div>
      </div>
    </>
  );
}

function TimeLens({ date, ms }: { date: Date; ms: boolean }) {
  const now = useNow(1000).getTime();
  const seconds = date.getTime() / 1000;
  return (
    <>
      <Header title="Unix time" detail={`${ms ? 'Milliseconds' : 'Seconds'} · ${countdown(date, now)}`} />
      <div className="lens-values">
        <Value label="Local" value={when(date)} />
        <Value label="UTC" value={date.toISOString().replace('.000', '')} />
        <Value label={ms ? 'Seconds' : 'Millis'} value={ms ? String(Math.floor(seconds)) : String(date.getTime())} />
      </div>
    </>
  );
}

function ColorLens({ color }: { color: HexColor }) {
  return (
    <>
      <Header title="Color" detail={color.a === 255 ? 'Opaque' : `${Math.round((color.a / 255) * 100)}% opacity`} />
      <div className="lens-color">
        <span className="lens-swatch" style={{ '--swatch': toRgb(color) } as React.CSSProperties} aria-hidden />
        <div className="lens-values">
          <Value label="HEX" value={toHex(color)} />
          <Value label="RGB" value={toRgb(color)} />
          <Value label="HSL" value={toHsl(color)} />
        </div>
      </div>
    </>
  );
}

function Body({ lens }: { lens: Lens }) {
  switch (lens.kind) {
    case 'json':
      return (
        <>
          <Header title="JSON" detail={summary(lens.node)}>
            <CopyButton title="Pretty" value={pretty(lens.node)} />
            <CopyButton title="Minified" value={minified(lens.node)} />
          </Header>
          <JsonTree node={lens.node} />
        </>
      );
    case 'jwt':
      return <JwtLens lens={lens} />;
    case 'base64':
      return (
        <>
          <Header title="Base64" detail={`${[...lens.text].length} characters decoded`}>
            {lens.json && <CopyButton title="Pretty" value={pretty(lens.json)} />}
            <CopyButton title="Text" value={lens.text} />
          </Header>
          {lens.json ? <JsonTree node={lens.json} /> : <pre className="lens-text lens-well">{lens.text}</pre>}
        </>
      );
    case 'query':
      return (
        <>
          <Header title="Parameters" detail={lens.base ?? `${lens.items.length} parameters`} />
          <div className="lens-values is-scroll">
            {lens.items.map((item, i) => (
              <Value key={i} label={item.name} value={item.value} />
            ))}
          </div>
        </>
      );
    case 'time':
      return <TimeLens date={lens.date} ms={lens.ms} />;
    case 'color':
      return <ColorLens color={lens.color} />;
  }
}

/** The card under the open shelf for the chip that was hovered or clicked. */
export function LensCard() {
  const text = useLens((s) => s.text);
  const { peek, unpeek } = useLens();
  // Kept while the island shrinks back, so the card is clipped away rather than blanking first.
  const [shown, setShown] = useState(text);
  if (text && text !== shown) setShown(text);
  const lens = shown ? lensOf(shown) : null;
  if (!lens || !shown) return null;
  return (
    <section
      key={shown}
      className={`lens-card${text ? '' : ' is-leaving'}`}
      aria-label={`${LABEL[lens.kind]} lens`}
      onPointerEnter={() => text && peek(text)}
      onPointerLeave={unpeek}
    >
      <Body lens={lens} />
    </section>
  );
}
