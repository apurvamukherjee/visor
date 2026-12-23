import { links } from '../../links';
import { features } from '../features';
import { visorFilm } from '../film';
import { openAlbum } from '../Photos/album';
import { stills, thumbUrl } from '../Photos/stills';
import { MacNativeBadge, WindowsLogo } from '../ui';
import './Visor.css';

// A taste of the film's stills under the player; the rest open in Photos.
const picks = stills.filter((s) => ['now-playing', 'lock-screen', 'coding-agents', 'mac-and-windows'].includes(s.file));

export function Visor() {
  const { version, build } = __RELEASE__;
  return (
    <div className="visor-app">
      <header className="visor-hero">
        <img src={`${import.meta.env.BASE_URL}icon.png`} alt="" width={96} height={96} />
        <div>
          <h1>Visor</h1>
          <p>Your MacBook’s notch, put to work: music, calendar, tasks, a file shelf and the HUDs, right where the camera sits. Now on Windows too, as an island at the top of the screen.</p>
          <div className="visor-actions">
            <a className="app-btn is-primary is-big" href={links.dmg}>Download for macOS</a>
            <a className="app-btn is-primary is-big" href={links.exe}><WindowsLogo /> Download for Windows</a>
            <a className="app-btn is-big" href={links.repo} target="_blank" rel="noreferrer">View on GitHub ↗</a>
          </div>
          <MacNativeBadge />
          <small className="app-muted">Version {version} ({build}) · Free and open source · macOS 14+ · Apple silicon · Windows 10 and 11</small>
        </div>
      </header>
      <video className="visor-film" src={visorFilm.src} poster={visorFilm.poster} controls playsInline preload="metadata" aria-label={visorFilm.label} />
      <div className="visor-stills">
        {picks.map((s) => (
          <button key={s.file} onClick={() => openAlbum('film')} title={s.title}>
            <img src={thumbUrl(s)} alt={s.title} loading="lazy" width={640} height={360} />
          </button>
        ))}
        <button className="app-btn" onClick={() => openAlbum('film')}>All {stills.length} stills in Photos ›</button>
      </div>
      <p className="visor-hint app-muted">Hover the notch at the top of the screen to try it, or open Visor Tasks from the Dock.</p>
      <ul className="visor-features">
        {features.map((f) => (
          <li key={f.title}>
            <img src={f.icon} alt="" width={36} height={36} />
            <div>
              <h3>{f.title}</h3>
              <p>{f.text}</p>
            </div>
          </li>
        ))}
      </ul>
    </div>
  );
}
