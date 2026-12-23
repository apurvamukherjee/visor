import film from '../../../assets/readme/visor-film.mp4';
import poster from '../../../assets/readme/visor-film.jpg';

// The 30-second Visor film: QuickTime plays it on the desktop and the Visor app shows it under the downloads.
export const visorFilm = {
  src: film,
  poster,
  label: 'The Visor film: the notch wakes, plays music, shows lyrics on the lock screen, takes tasks and runs servers, on a Mac and on Windows',
} as const;
