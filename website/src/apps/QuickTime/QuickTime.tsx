import { visorFilm } from '../film';
import './QuickTime.css';

export function QuickTime() {
  return (
    <div className="quicktime">
      <video src={visorFilm.src} poster={visorFilm.poster} autoPlay muted loop playsInline controls aria-label={visorFilm.label} />
    </div>
  );
}
