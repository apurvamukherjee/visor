import { describe, expect, it } from 'vitest';
import { containerPaths, count, foldable, lines, member, minified, parseJson, pretty, quoted } from './json';
import { base64Text, claimDate, countdown, readJwt, readLens, toHex, toHsl, toRgb, type HexColor } from './lens';

// The same cases as the Mac's scripts/check-cliplens.swift, so the two read a copy alike.

describe('JSON', () => {
  const text = '{"b": 1.50, "a": [true, null, "x\\ny"], "e": {}, "u": "é😀", "n": -0.5e3}';

  it('keeps key order and number spelling', () => {
    const lens = readLens(text);
    expect(lens?.kind).toBe('json');
    if (lens?.kind !== 'json') return;
    const node = lens.node;
    expect(minified(node)).toBe('{"b":1.50,"a":[true,null,"x\\ny"],"e":{},"u":"é😀","n":-0.5e3}');
    expect(pretty(node)).toBe(['{', '  "b": 1.50,', '  "a": [', '    true,', '    null,', '    "x\\ny"', '  ],', '  "e": {},', '  "u": "é😀",', '  "n": -0.5e3', '}'].join('\n'));
    expect(count(node)).toBe(5);
  });

  it('folds', () => {
    const node = parseJson(text);
    if (!node) throw new Error('not parsed');
    const all = lines(node);
    expect(all.length).toBe(pretty(node).split('\n').length);
    expect(new Set(all.map((l) => l.id)).size).toBe(all.length);
    const folded = lines(node, new Set(['$/1']));
    expect(folded.length).toBe(all.length - 4);
    expect(folded[2]).toEqual({ id: '$/1', path: '$/1', depth: 1, key: 'a', content: { kind: 'folded', object: false, count: 3 }, comma: true });
    expect(folded[3] && foldable(folded[3])).toBe(false);
    expect(containerPaths(node, 1)).toEqual(new Set(['$/1']));
    expect(lines(node, new Set(['$'])).length).toBe(1);
    const a = member(node, 'a');
    expect(a && count(a)).toBe(3);
  });

  it('turns down what isn’t a JSON document', () => {
    for (const bad of ['[1, 2,]', '{"a": 01}', '{"a": 1} x', '"just a string"', '{"a": "\\x"}', '['.repeat(300) + ']'.repeat(300)]) {
      expect(parseJson(bad), bad).toBeNull();
    }
    expect(parseJson('[[]]')).toEqual({ type: 'array', items: [{ type: 'array', items: [] }] });
    expect(quoted('tab\there "q" \u0001')).toBe('"tab\\there \\"q\\" \\u0001"');
    expect(readLens('{ print(1) }')).toBeNull();
  });
});

describe('JWT', () => {
  const header = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9';
  const payload = btoa('{"sub":"1234567890","name":"John Doe","iat":1516239022,"exp":1916239022}').replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');

  it('reads the header and claims', () => {
    const jwt = readLens(`${header}.${payload}.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c`);
    if (jwt?.kind !== 'jwt') throw new Error('not read');
    expect(member(jwt.header, 'alg')).toEqual({ type: 'string', value: 'HS256' });
    expect(member(jwt.payload, 'name')).toEqual({ type: 'string', value: 'John Doe' });
    expect(claimDate(jwt.payload, 'exp')?.getTime()).toBe(1_916_239_022_000);
    expect(claimDate(jwt.payload, 'iat')?.getTime()).toBe(1_516_239_022_000);
    expect(claimDate(jwt.payload, 'nbf')).toBeNull();
    expect(jwt.signed).toBe(true);
    expect(readJwt(`${header}.${payload}.`)?.signed).toBe(false);
  });

  it('leaves dotted names alone', () => {
    expect(readJwt('com.apple.Safari')).toBeNull();
    expect(readJwt('v1.2.3')).toBeNull();
  });
});

describe('Base64', () => {
  it('decodes readable text', () => {
    expect(readLens('SGVsbG8sIFZpc29yIQ==')).toEqual({ kind: 'base64', text: 'Hello, Visor!', json: null });
    const inner = readLens(btoa('{"ok":true}'));
    expect(inner?.kind === 'base64' && inner.json).toEqual({ type: 'object', members: [{ key: 'ok', value: { type: 'bool', value: true } }] });
    expect(base64Text('aGk_Pz8-Pj4')).toBe('hi???>>>');
  });

  it('leaves words, hashes and ids alone', () => {
    for (const text of ['Recommendation', '3c844eff48e5402082ac0a0df92c796fa115e719', '12345678', 'abc=def=']) expect(readLens(text), text).toBeNull();
  });
});

describe('URL parameters', () => {
  it('reads a link’s query', () => {
    const link = readLens('https://example.com/search?q=swift+ui&redirect=https%3A%2F%2Fa.b%2Fc&empty#top');
    if (link?.kind !== 'query') throw new Error('not read');
    expect(link.base).toBe('example.com/search');
    expect(link.items).toEqual([
      { name: 'q', value: 'swift ui' },
      { name: 'redirect', value: 'https://a.b/c' },
      { name: 'empty', value: '' },
    ]);
  });

  it('reads a bare query only when it looks like one', () => {
    const bare = readLens('utm_source=mail&utm_medium=email');
    expect(bare?.kind === 'query' && bare.base === null && bare.items.length).toBe(2);
    expect(readLens('?id=7')).toEqual({ kind: 'query', base: null, items: [{ name: 'id', value: '7' }] });
    for (const text of ['https://example.com/docs', 'x=1', 'a = 1 & b = 2']) expect(readLens(text), text).toBeNull();
  });
});

describe('Unix time', () => {
  it('reads seconds and milliseconds from 2001 to 2100', () => {
    expect(readLens('1734090000')).toEqual({ kind: 'time', date: new Date(1_734_090_000_000), ms: false });
    expect(readLens('1734090000123')).toEqual({ kind: 'time', date: new Date(1_734_090_000_123), ms: true });
    expect(readLens('1734090000.5')).toEqual({ kind: 'time', date: new Date(1_734_090_000_500), ms: false });
    for (const text of ['9876543210', '0123456789', '12345']) expect(readLens(text), text).toBeNull();
  });
});

describe('Hex color', () => {
  const color = (text: string) => {
    const lens = readLens(text);
    if (lens?.kind !== 'color') throw new Error(`${text} not read`);
    return lens.color as HexColor;
  };

  it('writes HEX, RGB and HSL', () => {
    const blue = color('#1e90ff');
    expect([toHex(blue), toRgb(blue), toHsl(blue)]).toEqual(['#1E90FF', 'rgb(30, 144, 255)', 'hsl(210, 100%, 56%)']);
    const red = color('#f00');
    expect([toHex(red), toHsl(red)]).toEqual(['#FF0000', 'hsl(0, 100%, 50%)']);
    const clear = color('#00000080');
    expect([toHex(clear), toRgb(clear), toHsl(clear)]).toEqual(['#00000080', 'rgba(0, 0, 0, 0.5)', 'hsla(0, 0%, 0%, 0.5)']);
    expect(toHsl(color('#808080'))).toBe('hsl(0, 0%, 50%)');
    for (const text of ['#12345', '#ggg']) expect(readLens(text), text).toBeNull();
  });
});

describe('nothing to read', () => {
  it('leaves prose alone', () => {
    for (const text of ['Meet at the cafe tomorrow, then call Sam.', '', 'hello']) expect(readLens(text), text).toBeNull();
  });
});

describe('countdown', () => {
  it('says how long until or since', () => {
    const now = 1_000_000_000_000;
    expect(countdown(new Date(now + (3 * 3600 + 12 * 60) * 1000), now)).toBe('in 3h 12m');
    expect(countdown(new Date(now - (4 * 60 + 2) * 1000), now)).toBe('4m 2s ago');
    expect(countdown(new Date(now + 2 * 86_400_000 + 3_600_000), now)).toBe('in 2d 1h');
    expect(countdown(new Date(now + 9000), now)).toBe('in 9s');
  });
});
