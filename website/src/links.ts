const repo = 'https://github.com/apurvamukherjee/visor-macos';

export const links = {
  repo,
  dmg: `${repo}/releases/latest/download/Visor.dmg`,
  // Releases since 3.9.0 carry the installer as Visor-Setup.exe too, so this always gets the newest, like the DMG.
  exe: `${repo}/releases/latest/download/Visor-Setup.exe`,
  releases: `${repo}/releases`,
  readme: `${repo}#readme`,
  changelog: `${repo}/blob/main/CHANGELOG.md`,
  issues: `${repo}/issues`,
  newIssue: `${repo}/issues/new`,
  license: `${repo}/blob/main/LICENSE`,
  author: 'https://github.com/apurvamukherjee',
  // MacNative's own embed: the listing link carries their referral tags, the badge is served by them.
  macnative: 'https://macnative.io/apps/visor?utm_source=macnative-badge&utm_medium=referral',
  macnativeBadge: (theme: 'light' | 'dark') => `https://macnative.io/badge?kind=listed&theme=${theme}&slug=visor`,
} as const;

// curl adds no quarantine flag, so Visor installed this way opens without the Gatekeeper warning.
export const INSTALL_CMD = 'curl -fsSL https://raw.githubusercontent.com/apurvamukherjee/visor-macos/main/scripts/install.sh | bash';
export const QUARANTINE_CMD = 'xattr -dr com.apple.quarantine /Applications/Visor.app';
export const OPEN_ANYWAY = 'click Done, then open System Settings › Privacy & Security, scroll to Security and click Open Anyway next to Visor';
