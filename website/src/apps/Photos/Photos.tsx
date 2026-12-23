import { useEffect, useState } from 'react';
import { wallpaperUrl, wallpapers } from '../../os/Wallpaper/wallpapers';
import { useSettings } from '../../store/settings';
import { useWindows } from '../../store/windows';
import { useAlbum, type Album } from './album';
import { fullUrl, stills, thumbUrl } from './stills';
import './Photos.css';

const albums: { id: Album; name: string }[] = [
  { id: 'film', name: 'Visor film' },
  { id: 'wallpapers', name: 'Wallpapers' },
];

export function Photos() {
  const album = useAlbum((s) => s.album);
  const setAlbum = useAlbum((s) => s.set);
  return (
    <div className="photos">
      <nav className="photos-albums" aria-label="Albums">
        {albums.map((a) => (
          <button key={a.id} className={album === a.id ? 'is-active' : ''} aria-pressed={album === a.id} onClick={() => setAlbum(a.id)}>{a.name}</button>
        ))}
      </nav>
      {album === 'film' ? <FilmAlbum key="film" /> : <WallpaperAlbum key="wallpapers" />}
    </div>
  );
}

function FilmAlbum() {
  const [open, setOpen] = useState<number | null>(null);
  const still = open === null ? null : stills[open];
  const step = (by: number) => setOpen((i) => (i === null ? i : (i + by + stills.length) % stills.length));

  useEffect(() => {
    if (open === null) return;
    const onKey = (e: KeyboardEvent) => {
      // Other windows keep their arrow keys; only the front Photos window pages through the stills.
      if (useWindows.getState().focused !== 'photos') return;
      if (e.key === 'ArrowRight') step(1);
      else if (e.key === 'ArrowLeft') step(-1);
      else if (e.key === 'Escape') setOpen(null);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open]);

  if (still && open !== null) {
    return (
      <div className="photos-view">
        <img src={fullUrl(still)} alt={still.title} />
        <div className="photos-bar">
          <button onClick={() => setOpen(null)}>‹ Visor film</button>
          <span><b>{still.title}</b> · {open + 1} of {stills.length}</span>
          <button onClick={() => step(-1)} aria-label="Previous photo">‹</button>
          <button onClick={() => step(1)} aria-label="Next photo">›</button>
        </div>
      </div>
    );
  }
  return (
    <>
      <header><h1>Visor film</h1><small>{stills.length} stills from the film, each feature drawn on a rendered laptop</small></header>
      <div className="photos-grid is-wide">
        {stills.map((s, i) => (
          <button key={s.file} onClick={() => setOpen(i)} title={s.title}>
            <img src={thumbUrl(s)} alt={s.title} loading="lazy" width={640} height={360} />
          </button>
        ))}
      </div>
    </>
  );
}

function WallpaperAlbum() {
  const [open, setOpen] = useState<number | null>(null);
  const current = useSettings((s) => s.wallpaper);
  const set = useSettings((s) => s.set);
  const photo = open === null ? null : wallpapers[open];
  return photo && open !== null ? (
    <div className="photos-view">
      <img src={wallpaperUrl(photo)} alt={photo.title} />
      <div className="photos-bar">
        <button onClick={() => setOpen(null)}>‹ Library</button>
        <span><b>{photo.title}</b> · {photo.artist}, {photo.year}</span>
        <button className="is-primary" onClick={() => set({ wallpaper: current === open ? 'auto' : open })}>{current === open ? 'Rotate wallpapers' : 'Set as Wallpaper'}</button>
      </div>
    </div>
  ) : (
    <>
      <header><h1>wallpapers</h1><small>{wallpapers.length} Japanese prints, public domain</small></header>
      <div className="photos-grid">
        {wallpapers.map((w, i) => (
          <button key={w.file} onClick={() => setOpen(i)} className={current === i ? 'is-current' : ''}>
            <img src={wallpaperUrl(w)} alt={w.title} loading="lazy" />
          </button>
        ))}
      </div>
    </>
  );
}
