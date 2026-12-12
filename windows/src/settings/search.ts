import type { PaneId } from './store';

// Every row Settings search can find. search.test.ts checks each still has its row, with the
// id and title, in Settings.tsx, so a renamed or removed row fails there and not in a search.
export interface SettingEntry {
  id: string;
  title: string;
  pane: PaneId;
  keywords?: string;
}

export const SETTINGS: SettingEntry[] = [
  { id: 'hoverOpen', title: 'Open on hover', pane: 'general', keywords: 'pointer mouse' },
  { id: 'hoverDelay', title: 'Hover delay', pane: 'general', keywords: 'wait slow fast' },
  { id: 'hideInFullscreen', title: 'Hide during full-screen apps', pane: 'general', keywords: 'game video' },
  { id: 'showBattery', title: 'Battery in the open island', pane: 'general', keywords: 'power charge' },
  { id: 'launchAtLogin', title: 'Start at sign-in', pane: 'general', keywords: 'login startup boot' },
  { id: 'replaceHud', title: 'Volume and brightness in the island', pane: 'general', keywords: 'hud flyout keys' },
  { id: 'hudControls', title: 'Controls', pane: 'general', keywords: 'hud volume brightness' },
  { id: 'hideFromCapture', title: 'Hide from screenshots and screen sharing', pane: 'general', keywords: 'privacy record' },
  { id: 'sneakPeek', title: 'Sneak peek on song change', pane: 'music', keywords: 'title track' },
  { id: 'vinyl', title: 'Vinyl record instead of cover', pane: 'music', keywords: 'album art' },
  { id: 'lyrics', title: 'Show lyrics below artist name', pane: 'music', keywords: 'words lrclib' },
  { id: 'liveScrub', title: 'Play from where you drag the timeline', pane: 'music', keywords: 'seek scrub position progress' },
  { id: 'callPause', title: 'Pause music when the mic comes on', pane: 'music', keywords: 'call meeting zoom teams microphone' },
  { id: 'edgeGlow', title: 'Glow around the screen edge while music plays', pane: 'music', keywords: 'light border' },
  { id: 'showCalendar', title: 'Calendar in the island', pane: 'calendar', keywords: 'events' },
  { id: 'meetingAlerts', title: 'Join button before video calls', pane: 'calendar', keywords: 'zoom meet teams webex' },
  { id: 'meetingLead', title: 'Show it before the call', pane: 'calendar', keywords: 'join early minutes' },
  { id: 'meetingGrace', title: 'Keep it after the start', pane: 'calendar', keywords: 'join late minutes' },
  { id: 'showWeather', title: 'Weather beside the calendar', pane: 'calendar', keywords: 'temperature forecast' },
  { id: 'calendars', title: 'ICS links, one per line', pane: 'calendar', keywords: 'outlook google icloud feed' },
  { id: 'showTasks', title: 'Tasks in the island', pane: 'calendar', keywords: 'todo' },
  { id: 'taskAlerts', title: 'Deadline alerts', pane: 'calendar', keywords: 'task due chime' },
  { id: 'taskAlertLead', title: 'Alert before the deadline', pane: 'calendar', keywords: 'task due minutes' },
  { id: 'catchScreenshots', title: 'Put new screenshots on the shelf', pane: 'shelf', keywords: 'capture' },
  { id: 'showDownloads', title: 'Download progress in the island', pane: 'shelf', keywords: 'browser file' },
  { id: 'clipboardHistory', title: 'Keep clipboard history', pane: 'shelf', keywords: 'copy paste text links' },
  { id: 'showTimer', title: 'Timer', pane: 'extras', keywords: 'countdown pomodoro' },
  { id: 'showMirror', title: 'Mirror', pane: 'extras', keywords: 'camera webcam' },
  { id: 'deviceAnimation', title: '3D model when headphones or a soundbar connect', pane: 'extras', keywords: 'airpods bluetooth' },
  { id: 'visualizer', title: 'Visualizer style', pane: 'extras', keywords: 'bars wave pet' },
  { id: 'copyText', title: 'Copy text from shelf images', pane: 'extras', keywords: 'ocr' },
  { id: 'devTab', title: 'Dev tab in the island', pane: 'developer', keywords: 'servers ports localhost agents' },
  { id: 'cli', title: 'visor command', pane: 'developer', keywords: 'cli terminal script run' },
  { id: 'claude', title: 'Claude Code', pane: 'developer', keywords: 'agent hooks ai' },
  { id: 'codex', title: 'Codex', pane: 'developer', keywords: 'agent notify ai' },
  { id: 'checkForUpdates', title: 'Check for updates daily', pane: 'about', keywords: 'version' },
];

/** Rows whose title or keywords hold every word typed, title matches first. */
export function search(query: string) {
  const words = query.toLowerCase().split(/\s+/).filter(Boolean);
  if (!words.length) return [];
  const hits = SETTINGS.filter((e) => words.every((w) => `${e.title} ${e.keywords ?? ''} ${e.pane}`.toLowerCase().includes(w)));
  const inTitle = (e: SettingEntry) => (words.every((w) => e.title.toLowerCase().includes(w)) ? 0 : 1);
  return hits.sort((a, b) => inTitle(a) - inTitle(b));
}
