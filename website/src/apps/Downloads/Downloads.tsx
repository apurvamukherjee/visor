import { INSTALL_CMD, QUARANTINE_CMD, links } from '../../links';
import { Command, WindowsLogo } from '../ui';
import './Downloads.css';

export function Downloads() {
  const { version, build, date } = __RELEASE__;
  return (
    <div className="downloads">
      <div className="downloads-file">
        <img src={`${import.meta.env.BASE_URL}icon.png`} alt="" width={64} height={64} />
        <div>
          <b>Visor.dmg</b>
          <span className="app-muted">Version {version} ({build}){date && ` · ${date}`}</span>
        </div>
      </div>
      <p className="downloads-quick">
        Quickest: paste this in Terminal. It installs the latest Visor and opens it, with no security warning.
        <Command text={INSTALL_CMD} />
      </p>
      <a className="app-btn is-primary is-big downloads-cta" href={links.dmg}>Download Visor {version}</a>
      <ol className="downloads-steps">
        <li>Open <b>Visor.dmg</b> and drag Visor into <b>Applications</b>.</li>
        <li>
          Open Visor. Builds are self-signed, not notarized, so macOS says it can’t verify Visor the first time.
          Click <b>Done</b>, open <b>System Settings › Privacy &amp; Security</b>, scroll to Security and click <b>Open Anyway</b>.
        </li>
        <li>
          No Open Anyway button? Run this in Terminal instead:
          <Command text={QUARANTINE_CMD} />
        </li>
      </ol>
      <p className="app-muted downloads-foot">
        Needs macOS 14 Sonoma or later on Apple silicon. <a href={links.releases} target="_blank" rel="noreferrer">All releases ↗</a>
      </p>
      <a className="app-btn is-big downloads-cta downloads-windows" href={links.exe}><WindowsLogo /> Download for Windows</a>
      <p className="app-muted downloads-foot">
        Windows 10 or 11. Installs for your user only, no admin needed. The installer isn’t signed yet, so SmartScreen asks once: More info › Run anyway.
      </p>
    </div>
  );
}
