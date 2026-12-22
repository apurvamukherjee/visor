import { INSTALL_CMD, QUARANTINE_CMD, links } from '../../links';
import { apps, type AppId } from '../apps';

export type Effect = { kind: 'open'; app: AppId } | { kind: 'url'; href: string } | { kind: 'clear' } | { kind: 'quit' };

export interface Result {
  lines: string[];
  effect?: Effect;
}

const HELP: [string, string][] = [
  ['help', 'this list'],
  ['about', 'what Visor is'],
  ['version', 'the latest release'],
  ['download', 'download Visor.dmg'],
  ['install', 'how to install'],
  ['repo', 'open the GitHub repo'],
  ['changelog', 'what changed in each version'],
  ['issues', 'report a bug'],
  ['shortcuts', 'keyboard shortcuts'],
  ['open <app>', 'open an app, e.g. open notes'],
  ['neofetch', 'about this Mac'],
  ['cowsay <text>', 'moo'],
  ['clear', 'wipe the screen'],
];

const COMMANDS = HELP.map(([c]) => c.split(' ')[0] ?? c);

// Tab completes a command, or the app after `open`, when exactly one matches, as zsh does.
export function complete(input: string): string {
  const open = /^open\s+(\S*)$/i.exec(input);
  if (open) {
    const q = (open[1] ?? '').toLowerCase();
    const hits = (Object.keys(apps) as AppId[]).filter((id) => id.startsWith(q));
    return hits.length === 1 ? `open ${hits[0]}` : input;
  }
  if (/\s/.test(input)) return input;
  const hits = COMMANDS.filter((c) => c.startsWith(input.toLowerCase()));
  return hits.length === 1 ? `${hits[0]} ` : input;
}

function cowsay(text: string) {
  const t = text || 'moo';
  return [` ${'_'.repeat(t.length + 2)}`, `< ${t} >`, ` ${'-'.repeat(t.length + 2)}`, '        \\   ^__^', '         \\  (oo)\\_______', '            (__)\\       )\\/\\', '                ||----w |', '                ||     ||'];
}

function findApp(name: string): AppId | undefined {
  const q = name.toLowerCase().replace(/\.app$/, '');
  return (Object.keys(apps) as AppId[]).find((id) => id === q || apps[id].name.toLowerCase() === q);
}

export function run(input: string, version: string): Result {
  const [cmd = '', ...rest] = input.trim().split(/\s+/);
  const arg = rest.join(' ');
  switch (cmd.toLowerCase()) {
    case '':
      return { lines: [] };
    case 'help':
      return { lines: HELP.map(([c, d]) => `${c.padEnd(15)} ${d}`) };
    case 'about':
      return { lines: ['Visor turns the notch on your MacBook into something you can use:', 'music, calendar, a file shelf and the HUDs, right where the camera sits.', 'Free and open source (GPL-3.0), by Apurva Mukherjee.'] };
    case 'version':
      return { lines: [`Visor ${version}`] };
    case 'download':
      return { lines: ['Downloading Visor.dmg…'], effect: { kind: 'url', href: links.dmg } };
    case 'install':
      return { lines: ['Paste this in your own Terminal (this one is a website):', `   ${INSTALL_CMD}`, 'It installs the latest Visor and opens it, with no security warning.', 'Prefer the DMG? Type download, open Visor once, then click Open Anyway', 'in System Settings › Privacy & Security. Last resort:', `   ${QUARANTINE_CMD}`] };
    case 'xattr':
      return { lines: ['Run that in your own Terminal, not this one. This one is a website.'] };
    case 'brew':
      if (/coffee|tea/i.test(arg)) return { lines: ['Error 418: I’m a teapot. ☕️'] };
      return { lines: ['Run this in your own Terminal:', '   brew install --cask apurvamukherjee/tap/visor'] };
    case 'repo':
      return { lines: [`Opening ${links.repo}`], effect: { kind: 'url', href: links.repo } };
    case 'changelog':
      return { lines: ['Opening the changelog…'], effect: { kind: 'url', href: links.changelog } };
    case 'issues':
      return { lines: ['Opening a new issue…'], effect: { kind: 'url', href: links.newIssue } };
    case 'shortcuts':
      return { lines: ['⌘ ⇧ I   open or close the notch', '⌘ ⇧ H   sneak peek at what is playing', '⌘ K     search apps (this site)', 'Space   play or pause (this site)', '⌃ ⌘ Q   lock the screen', 'Tab     complete a command; ⌃L clears, ⌃C cancels'] };
    case 'open': {
      const app = findApp(arg);
      return app ? { lines: [], effect: { kind: 'open', app } } : { lines: [`The application “${arg}” can’t be found.`] };
    }
    case 'neofetch':
      return { lines: ['      ●       visitor@visorbook', '    ●●●●●     OS: macOS (in a browser)', '   ●●● ●●●    Host: MacBook with a notch', '    ●●●●●     Shell: zsh, sort of', '      ●       Notch: Visor ' + version] };
    case 'cowsay':
      return { lines: cowsay(arg) };
    case 'sudo':
      // xkcd 149.
      if (arg.toLowerCase() === 'make me a sandwich') return { lines: ['Okay.'] };
      return { lines: ['visitor is not in the sudoers file. This incident will be reported.'] };
    case 'make':
      return { lines: [arg.toLowerCase() === 'me a sandwich' ? 'What? Make it yourself.' : `make: *** No rule to make target '${arg || 'all'}'.  Stop.`] };
    case 'sl':
      // The classic punishment for typing ls too fast.
      return { lines: ['      ____', '  ___|o  o|________________', ' |  _ VISOR EXPRESS  _  _  |', ' |_| |______________| |_| |_|', "   'o--o'          'o--o'    choo choo", '', 'You meant ls. Have a train anyway.'] };
    case 'ls':
      return { lines: ['Applications  Desktop  Downloads  Visor.dmg  wallpapers'] };
    case 'whoami':
      return { lines: ['visitor'] };
    case 'echo':
      return { lines: [arg] };
    case 'clear':
      return { lines: [], effect: { kind: 'clear' } };
    case 'exit':
    case 'logout':
      return { lines: ['[Process completed]'], effect: { kind: 'quit' } };
    case 'vim':
    case 'vi':
      return { lines: ['Opening vim… just kidding. You would never get out.', 'Hint for real life: :q'] };
    case ':q':
    case ':q!':
    case ':wq':
      return { lines: ['There was no vim. But you knew how to quit it, which puts you ahead of most of us.'] };
    default:
      return { lines: [`zsh: command not found: ${cmd}`, 'Type help to see what works.'] };
  }
}
