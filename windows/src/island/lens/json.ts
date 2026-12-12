/**
 * JSON kept in the order it was written, for the clipboard lens's pretty and minified copies and its
 * foldable view. `JSON.parse` moves number-like keys first and rounds big ids; this keeps both as written.
 * The Mac's JSONNode.swift, line for line where it matters.
 */
export type JsonNode =
  | { type: 'object'; members: { key: string; value: JsonNode }[] }
  | { type: 'array'; items: JsonNode[] }
  | { type: 'string'; value: string }
  /** The number as written, so `1.50` and big ids copy back unchanged. */
  | { type: 'number'; raw: string }
  | { type: 'bool'; value: boolean }
  | { type: 'null' };

export const isContainer = (n: JsonNode) => n.type === 'object' || n.type === 'array';
export const member = (n: JsonNode, key: string) => (n.type === 'object' ? n.members.find((m) => m.key === key)?.value : undefined);
export const count = (n: JsonNode) => (n.type === 'object' ? n.members.length : n.type === 'array' ? n.items.length : 0);

export function quoted(s: string) {
  let out = '"';
  for (const ch of s) {
    const c = ch.codePointAt(0) ?? 0;
    if (ch === '"') out += '\\"';
    else if (ch === '\\') out += '\\\\';
    else if (ch === '\n') out += '\\n';
    else if (ch === '\r') out += '\\r';
    else if (ch === '\t') out += '\\t';
    else if (ch === '\b') out += '\\b';
    else if (ch === '\f') out += '\\f';
    else if (c < 0x20) out += `\\u${c.toString(16).padStart(4, '0')}`;
    else out += ch;
  }
  return out + '"';
}

/** A string, number, bool or null as it reads in JSON. */
export function scalarText(n: JsonNode): string {
  switch (n.type) {
    case 'string':
      return quoted(n.value);
    case 'number':
      return n.raw;
    case 'bool':
      return n.value ? 'true' : 'false';
    case 'null':
      return 'null';
    case 'object':
      return '{}';
    case 'array':
      return '[]';
  }
}

function write(n: JsonNode, indent: number, pretty: boolean): string {
  const pad = pretty ? '  '.repeat(indent + 1) : '';
  const close = pretty ? '  '.repeat(indent) : '';
  const nl = pretty ? '\n' : '';
  if (n.type === 'object') {
    if (!n.members.length) return '{}';
    const body = n.members.map((m) => pad + quoted(m.key) + (pretty ? ': ' : ':') + write(m.value, indent + 1, pretty));
    return '{' + nl + body.join(',' + nl) + nl + close + '}';
  }
  if (n.type === 'array') {
    if (!n.items.length) return '[]';
    const body = n.items.map((v) => pad + write(v, indent + 1, pretty));
    return '[' + nl + body.join(',' + nl) + nl + close + ']';
  }
  return scalarText(n);
}

/** Two-space indents, `"key": value`, keys in their original order. */
export const pretty = (n: JsonNode) => write(n, 0, true);
export const minified = (n: JsonNode) => write(n, 0, false);

// Deep enough for any real document, shallow enough not to blow the stack.
const MAX_DEPTH = 256;
const NUMBER = /-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?/y;
const SPACE = /[ \n\r\t]*/y;
const LITERALS: [string, JsonNode][] = [
  ['true', { type: 'bool', value: true }],
  ['false', { type: 'bool', value: false }],
  ['null', { type: 'null' }],
];

class Parser {
  i = 0;
  constructor(readonly s: string) {}

  space() {
    SPACE.lastIndex = this.i;
    SPACE.exec(this.s);
    this.i = SPACE.lastIndex;
  }

  value(depth: number): JsonNode | null {
    if (depth >= MAX_DEPTH) return null;
    this.space();
    const c = this.s[this.i];
    if (c === '{') return this.object(depth);
    if (c === '[') return this.array(depth);
    if (c === '"') {
      const value = this.string();
      return value === null ? null : { type: 'string', value };
    }
    for (const [word, node] of LITERALS) {
      if (this.s.startsWith(word, this.i)) {
        this.i += word.length;
        return node;
      }
    }
    NUMBER.lastIndex = this.i;
    const m = NUMBER.exec(this.s);
    if (!m) return null;
    this.i = NUMBER.lastIndex;
    return { type: 'number', raw: m[0] };
  }

  object(depth: number): JsonNode | null {
    this.i++;
    const members: { key: string; value: JsonNode }[] = [];
    this.space();
    if (this.s[this.i] === '}') {
      this.i++;
      return { type: 'object', members };
    }
    for (;;) {
      this.space();
      if (this.s[this.i] !== '"') return null;
      const key = this.string();
      if (key === null) return null;
      this.space();
      if (this.s[this.i] !== ':') return null;
      this.i++;
      const value = this.value(depth + 1);
      if (!value) return null;
      members.push({ key, value });
      this.space();
      const c = this.s[this.i++];
      if (c === ',') continue;
      if (c === '}') return { type: 'object', members };
      return null;
    }
  }

  array(depth: number): JsonNode | null {
    this.i++;
    const items: JsonNode[] = [];
    this.space();
    if (this.s[this.i] === ']') {
      this.i++;
      return { type: 'array', items };
    }
    for (;;) {
      const value = this.value(depth + 1);
      if (!value) return null;
      items.push(value);
      this.space();
      const c = this.s[this.i++];
      if (c === ',') continue;
      if (c === ']') return { type: 'array', items };
      return null;
    }
  }

  string(): string | null {
    // From the opening quote to its closing one, escapes included; JSON.parse then reads the escapes.
    const start = this.i;
    this.i++;
    while (this.i < this.s.length) {
      const c = this.s[this.i] ?? '';
      if (c === '"') {
        this.i++;
        try {
          return JSON.parse(this.s.slice(start, this.i)) as string;
        } catch {
          return null;
        }
      }
      if (c === '\\') this.i++;
      else if (c < ' ') return null;
      this.i++;
    }
    return null;
  }
}

/** A whole JSON object or array, or null. A lone string or number isn't one. */
export function parseJson(text: string): JsonNode | null {
  const p = new Parser(text);
  const node = p.value(0);
  if (!node || !isContainer(node)) return null;
  p.space();
  return p.i === text.length ? node : null;
}

/** One line of the lens's JSON view. */
export interface JsonLine {
  id: string;
  /** The container this line opens or folds, for the fold button. */
  path: string;
  depth: number;
  key: string | null;
  content: { kind: 'open' | 'close'; object: boolean } | { kind: 'folded'; object: boolean; count: number } | { kind: 'scalar'; node: JsonNode };
  comma: boolean;
}

export const foldable = (l: JsonLine) => l.content.kind === 'open' || (l.content.kind === 'folded' && l.content.count > 0);

/** The lines to draw, with the containers at `collapsed` paths folded. */
export function lines(root: JsonNode, collapsed: ReadonlySet<string> = new Set()): JsonLine[] {
  const out: JsonLine[] = [];
  const walk = (n: JsonNode, key: string | null, path: string, depth: number, comma: boolean) => {
    if (n.type !== 'object' && n.type !== 'array') {
      out.push({ id: path, path, depth, key, content: { kind: 'scalar', node: n }, comma });
      return;
    }
    const object = n.type === 'object';
    const children: [string | null, JsonNode][] = n.type === 'object' ? n.members.map((m) => [m.key, m.value]) : n.items.map((v) => [null, v]);
    if (!children.length || collapsed.has(path)) {
      out.push({ id: path, path, depth, key, content: { kind: 'folded', object, count: children.length }, comma });
      return;
    }
    out.push({ id: path + '<', path, depth, key, content: { kind: 'open', object }, comma: false });
    children.forEach(([k, v], i) => walk(v, k, `${path}/${i}`, depth + 1, i < children.length - 1));
    out.push({ id: path + '>', path, depth, key: null, content: { kind: 'close', object }, comma });
  };
  walk(root, null, '$', 0, false);
  return out;
}

/** Paths of every container at `depth` or deeper, to fold a big document. */
export const containerPaths = (root: JsonNode, depth: number) => new Set(lines(root).filter((l) => l.depth >= depth && foldable(l)).map((l) => l.path));
