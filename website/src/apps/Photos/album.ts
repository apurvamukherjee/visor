import { create } from 'zustand';
import { useWindows } from '../../store/windows';

export type Album = 'film' | 'wallpapers';

// Which album Photos shows, so the desktop's wallpapers folder and the Visor window can each open the right one.
export const useAlbum = create<{ album: Album; set: (album: Album) => void }>((set) => ({
  album: 'film',
  set: (album) => set({ album }),
}));

export function openAlbum(album: Album) {
  useAlbum.getState().set(album);
  useWindows.getState().open('photos');
}
