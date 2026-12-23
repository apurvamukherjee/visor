export interface Still {
  file: string;
  title: string;
}

// Frames from the Visor film, in the order the film tells it: the desk, the notch, the 24 features, then Mac and Windows.
// Served from public/gallery as 640px thumbnails and 1920px copies, made from the full-size JPGs in assets/gallery.
export const stills: [Still, ...Still[]] = [
  { file: 'visor-at-dawn', title: 'Visor at dawn' },
  { file: 'visor-at-noon', title: 'Visor at noon' },
  { file: 'visor-at-dusk', title: 'Visor at dusk' },
  { file: 'the-notch-asleep', title: 'The notch, asleep' },
  { file: 'the-notch-open', title: 'The notch, open' },
  { file: 'now-playing', title: 'Now Playing' },
  { file: 'vinyl', title: 'Vinyl' },
  { file: 'lock-screen', title: 'Lock screen player, on Mac' },
  { file: 'synced-lyrics', title: 'Synced lyrics' },
  { file: 'edge-glow', title: 'Edge glow' },
  { file: 'headphones', title: 'Headphones' },
  { file: 'playing-on', title: 'Playing On, on Mac' },
  { file: 'tasks', title: 'Tasks' },
  { file: 'calendar', title: 'Calendar' },
  { file: 'join-calls', title: 'Join calls' },
  { file: 'pauses-for-calls', title: 'Pauses for calls' },
  { file: 'mirror', title: 'Mirror' },
  { file: 'file-shelf', title: 'File shelf' },
  { file: 'share-files', title: 'Share files' },
  { file: 'clipboard-history', title: 'Clipboard history' },
  { file: 'clipboard-lens', title: 'Clipboard lens' },
  { file: 'timer', title: 'Timer' },
  { file: 'downloads', title: 'Downloads' },
  { file: 'volume-and-brightness', title: 'Volume and brightness' },
  { file: 'battery', title: 'Battery' },
  { file: 'camera-and-mic-in-use', title: 'Camera and mic in use' },
  { file: 'build-progress', title: 'Build progress' },
  { file: 'coding-agents', title: 'Coding agents' },
  { file: 'local-servers', title: 'Local servers' },
  { file: 'lock-screen-lyrics', title: 'Lyrics on the lock screen' },
  { file: 'all-24-features', title: '24 features, one notch' },
  { file: 'mac-and-windows', title: 'Mac and Windows' },
  { file: 'mac-and-windows-side', title: 'Mac and Windows, side by side' },
  { file: 'visor-logo', title: 'Visor, free and open source' },
];

const base = `${import.meta.env.BASE_URL}gallery`;
export const thumbUrl = (s: Still) => `${base}/thumb/${s.file}.webp`;
export const fullUrl = (s: Still) => `${base}/full/${s.file}.webp`;
