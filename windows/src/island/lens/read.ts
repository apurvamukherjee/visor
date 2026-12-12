import { member, parseJson, type JsonNode } from './json';

/**
 * What the shelf's clipboard lens recognises in something you copied: JSON, a JWT, Base64, URL
 * parameters, a Unix time or a hex color. Everything is decoded here, on the PC; nothing is sent
 * anywhere, and a JWT's signature is never checked. The Mac's ClipLens.swift, detector for detector.
 */
export type Lens =
  | { kind: 'json'; node: JsonNode }
  | { kind: 'jwt'; header: JsonNode; payload: JsonNode; signed: boolean }
  | { kind: 'base64'; text: string; json: JsonNode | null }
  | { kind: 'query'; base: string | null; items: { name: string; value: string }[] }
  | { kind: 'time'; date: Date; ms: boolean }
  | { kind: 'color'; color: HexColor };

export interface HexColor {
  /** 0–255 each; 255 alpha is opaque. */
  r: number;
  g: number;
  b: number;
  a: number;
}

/** The chip on a clipboard card. */
export const LABEL: Record<Lens['kind'], string> = { json: 'JSON', jwt: 'JWT', base64: 'Base64', query: 'Params', time: 'Time', color: 'Color' };

// Long text is still copied and shown; it just isn't read for the lens.
const MAX_LENGTH = 20_000;

/** The first reading that fits, most specific first, or null. */
export function readLens(raw: string): Lens | null {
  const text = raw.trim();
  if (!text || text.length > MAX_LENGTH) return null;
  const color = hexColor(text);
  if (color) return { kind: 'color', color };
  const time = timestamp(text);
  if (time) return { kind: 'time', ...time };
  const jwt = readJwt(text);
  if (jwt) return jwt;
  if (text[0] === '{' || text[0] === '[') {
    const node = parseJson(text);
    if (node) return { kind: 'json', node };
  }
  const query = readQuery(text);
  if (query) return query;
  const decoded = base64Text(text);
  if (decoded !== null) return { kind: 'base64', text: decoded, json: parseJson(decoded) };
  return null;
}

// 2001 to 2100, so a phone number or an order id isn't read as a date.
const SECONDS = [1_000_000_000, 4_102_444_800] as const;
const inRange = (s: number) => s >= SECONDS[0] && s <= SECONDS[1];

/** Seconds (10 digits, maybe with a fraction) or milliseconds (13 digits). */
export function timestamp(text: string): { date: Date; ms: boolean } | null {
  const m = /^(\d+)(?:\.(\d+))?$/.exec(text);
  const whole = m?.[1];
  if (!m || !whole) return null;
  const value = Number(text);
  if (whole.length === 10 && inRange(value)) return { date: new Date(value * 1000), ms: false };
  if (whole.length === 13 && m[2] === undefined && inRange(value / 1000)) return { date: new Date(value), ms: true };
  return null;
}

/** Bytes from standard or URL-safe Base64, with or without padding. */
export function base64Bytes(text: string): Uint8Array | null {
  let s = text.replace(/-/g, '+').replace(/_/g, '/').replace(/=+$/, '');
  if (s.length % 4 === 1 || /[^A-Za-z0-9+/]/.test(s)) return null;
  s += '='.repeat((4 - (s.length % 4)) % 4);
  try {
    return Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
  } catch {
    return null;
  }
}

const utf8 = (bytes: Uint8Array) => {
  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  } catch {
    return null;
  }
};

// Control characters other than tab, newline and return, unassigned code points and the replacement character.
const UNREADABLE = /[^\P{Cc}\t\n\r]|\p{Cn}|\u{FFFD}/u;

/** Base64 (standard or URL-safe) that decodes to readable UTF-8 text. */
export function base64Text(text: string): string | null {
  const compact = text.replace(/[\r\n]/g, '');
  if (compact.length < 8 || compact.length % 4 === 1 || /^\d+$/.test(compact) || !/^[A-Za-z0-9+/\-_=]+$/.test(compact)) return null;
  // Padding only at the end, at most two.
  const unpadded = compact.replace(/=+$/, '');
  if (compact.length - unpadded.length > 2 || unpadded.includes('=')) return null;
  const bytes = base64Bytes(compact);
  const decoded = bytes && utf8(bytes);
  if (!decoded || [...decoded].length < 4 || UNREADABLE.test(decoded)) return null;
  return decoded;
}

const jsonFrom = (part: string) => {
  const bytes = base64Bytes(part);
  const text = bytes && utf8(bytes);
  return text ? parseJson(text) : null;
};

/** A JSON Web Token's header and claims. The signature isn't checked. */
export function readJwt(text: string): Extract<Lens, { kind: 'jwt' }> | null {
  const parts = text.split('.');
  if (parts.length !== 3 || !parts[0] || !parts[1] || !parts.every((p) => /^[A-Za-z0-9\-_=]*$/.test(p))) return null;
  const header = jsonFrom(parts[0]);
  if (!header || (member(header, 'alg') === undefined && member(header, 'typ') === undefined)) return null;
  const payload = jsonFrom(parts[1]);
  if (payload?.type !== 'object') return null;
  return { kind: 'jwt', header, payload, signed: parts[2] !== '' };
}

/** A claim's date, from its seconds, or null. */
export function claimDate(payload: JsonNode, claim: 'exp' | 'iat' | 'nbf') {
  const v = member(payload, claim);
  if (v?.type !== 'number') return null;
  const s = Number(v.raw);
  return Number.isFinite(s) ? new Date(s * 1000) : null;
}

const decodePart = (part: string) => {
  const spaced = part.replace(/\+/g, ' ');
  try {
    return decodeURIComponent(spaced);
  } catch {
    return spaced;
  }
};

/** A link's query, or a bare `a=1&b=2` string, with every value decoded. */
export function readQuery(text: string): Extract<Lens, { kind: 'query' }> | null {
  if (/\s/.test(text)) return null;
  let query: string;
  let base: string | null = null;
  const link = /^https?:\/\//i.test(text) ? safeUrl(text) : null;
  if (link) {
    const mark = text.indexOf('?');
    if (mark < 0) return null;
    const hash = text.indexOf('#', mark);
    query = text.slice(mark + 1, hash < 0 ? undefined : hash);
    base = link.host + link.pathname;
  } else {
    // A bare query needs two pairs or a leading "?", so `x=1` in code isn't one.
    const trimmed = text.startsWith('?') ? text.slice(1) : text;
    if (!text.startsWith('?') && !trimmed.includes('&')) return null;
    query = trimmed;
  }
  const items: { name: string; value: string }[] = [];
  for (const pair of query.split('&').filter(Boolean)) {
    const eq = pair.indexOf('=');
    const rawName = eq < 0 ? pair : pair.slice(0, eq);
    const name = decodePart(rawName);
    if (!name) return null;
    // A bare query's names look like names, not prose.
    if (base === null && (eq < 0 || !/^[A-Za-z0-9_\-.[\]%]+$/.test(rawName))) return null;
    items.push({ name, value: eq < 0 ? '' : decodePart(pair.slice(eq + 1)) });
  }
  return items.length ? { kind: 'query', base, items } : null;
}

const safeUrl = (text: string) => {
  try {
    return new URL(text);
  } catch {
    return null;
  }
};

/** `#RGB`, `#RGBA`, `#RRGGBB` or `#RRGGBBAA`. */
export function hexColor(text: string): HexColor | null {
  let d = /^#([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.exec(text)?.[1];
  if (!d) return null;
  if (d.length <= 4) d = [...d].map((c) => c + c).join('');
  if (d.length === 6) d += 'ff';
  const full = d;
  const n = (i: number) => parseInt(full.slice(i, i + 2), 16);
  return { r: n(0), g: n(2), b: n(4), a: n(6) };
}

const hex2 = (n: number) => n.toString(16).toUpperCase().padStart(2, '0');
const alphaText = (c: HexColor) => String(Math.round((c.a / 255) * 100) / 100);

export const toHex = (c: HexColor) => `#${hex2(c.r)}${hex2(c.g)}${hex2(c.b)}${c.a === 255 ? '' : hex2(c.a)}`;
export const toRgb = (c: HexColor) => (c.a === 255 ? `rgb(${c.r}, ${c.g}, ${c.b})` : `rgba(${c.r}, ${c.g}, ${c.b}, ${alphaText(c)})`);

/** Hue in degrees, saturation and lightness in percent, rounded. */
export function hslValues(c: HexColor) {
  const r = c.r / 255;
  const g = c.g / 255;
  const b = c.b / 255;
  const high = Math.max(r, g, b);
  const low = Math.min(r, g, b);
  const l = (high + low) / 2;
  const delta = high - low;
  if (delta === 0) return { h: 0, s: 0, l: Math.round(l * 100) };
  const s = delta / (1 - Math.abs(2 * l - 1));
  let h = high === r ? ((g - b) / delta) % 6 : high === g ? (b - r) / delta + 2 : (r - g) / delta + 4;
  h *= 60;
  if (h < 0) h += 360;
  return { h: Math.round(h) % 360, s: Math.round(s * 100), l: Math.round(l * 100) };
}

export function toHsl(c: HexColor) {
  const { h, s, l } = hslValues(c);
  return c.a === 255 ? `hsl(${h}, ${s}%, ${l}%)` : `hsla(${h}, ${s}%, ${l}%, ${alphaText(c)})`;
}

/** "in 3h 12m" or "4m 2s ago", for a JWT's expiry. */
export function countdown(to: Date, now: number) {
  const left = Math.round((to.getTime() - now) / 1000);
  const s = Math.abs(left);
  const d = Math.floor(s / 86_400);
  const h = Math.floor((s % 86_400) / 3600);
  const m = Math.floor((s % 3600) / 60);
  const parts = d ? [`${d}d`, `${h}h`] : h ? [`${h}h`, `${m}m`] : [`${m}m`, `${s % 60}s`];
  const span = (m === 0 && !h && !d ? [`${s % 60}s`] : parts).join(' ');
  return left >= 0 ? `in ${span}` : `${span} ago`;
}
