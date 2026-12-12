import { useState } from 'react';
import { copyToClipboard, report } from '../native';
import { useClipboard } from './commands';
import { LensChip } from './lens/Lens';
import { useShelf } from './store';

const link = (text: string) => {
  const t = text.trim();
  return /^https?:\/\/\S+$/i.test(t) ? new URL(t) : null;
};
// ponytail: a few lines or code punctuation; the Mac's ClipText.looksLikeCode is the same guess.
const looksLikeCode = (text: string) => /\n[ \t]+\S/.test(text) || (text.match(/[{};]|=>|\(\)/g)?.length ?? 0) >= 3;

export const markdownLink = (url: URL) => `[${url.host}${url.pathname === '/' ? '' : url.pathname}](${url.href})`;
export const codeBlock = (text: string) => `\`\`\`\n${text.replace(/\n$/, '')}\n\`\`\``;

/** One copied text or link: a click copies it again; pin keeps it on the shelf. */
export function ClipCard({ text, pinned }: { text: string; pinned: boolean }) {
  const [copied, setCopied] = useState(false);
  const { pin, unpin } = useShelf();
  const url = link(text);
  const code = !url && looksLikeCode(text);
  const copy = (value: string) =>
    copyToClipboard(value).then(() => {
      setCopied(true);
      setTimeout(() => setCopied(false), 1200);
    }, report);
  return (
    <li className={`clip${code ? ' is-code' : ''}`}>
      <button className="clip-body" title="Click to copy" aria-label={`Copy ${url ? 'link' : 'text'}: ${text.slice(0, 80)}`} onClick={() => void copy(text)}>
        <small>{copied ? 'Copied' : url ? 'Link' : code ? 'Code' : 'Text'}</small>
        <span>{url ? `${url.host}${url.pathname}` : text}</span>
      </button>
      <LensChip text={text} />
      <span className="clip-actions">
        {url ? (
          <button title="Copy as Markdown link" aria-label="Copy as Markdown link" onClick={() => void copy(markdownLink(url))}>
            [ ]
          </button>
        ) : (
          <button title="Copy as code block" aria-label="Copy as code block" onClick={() => void copy(codeBlock(text))}>
            {'</>'}
          </button>
        )}
        <button title={pinned ? 'Take off the shelf' : 'Pin to the shelf'} aria-label={pinned ? 'Take off the shelf' : 'Pin to the shelf'} onClick={() => (pinned ? unpin(text) : pin(text))}>
          {pinned ? '✕' : '📌'}
        </button>
      </span>
    </li>
  );
}

/** The shelf's Clipboard side: what you copied lately, newest first. */
export function ClipboardList() {
  const entries = useClipboard((s) => s.entries);
  const notes = useShelf((s) => s.notes);
  const fresh = entries.filter((e) => !notes.includes(e.text));
  if (!fresh.length) return <p className="shelf-empty">Copy some text or a link</p>;
  return (
    <ul className="shelf-files" aria-label="Clipboard">
      {fresh.map((e) => (
        <ClipCard key={e.text} text={e.text} pinned={false} />
      ))}
    </ul>
  );
}
