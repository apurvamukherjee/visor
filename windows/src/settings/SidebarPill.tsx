import { useLayoutEffect, useRef, useState } from 'react';

/**
 * Windows 11's selection pill, which slides from the old item to the new one rather than jumping.
 * Rendered inside a `.sidebar`; it finds the item marked aria-current and follows it.
 */
export function SidebarPill({ current }: { current: string | null }) {
  const ref = useRef<HTMLElement>(null);
  const [place, setPlace] = useState<{ top: number; moved: boolean } | null>(null);
  useLayoutEffect(() => {
    const nav = ref.current?.parentElement;
    const item = nav?.querySelector<HTMLElement>('[aria-current="page"]');
    // The first placement doesn't slide in from the top of the window.
    setPlace((was) => (item ? { top: item.offsetTop + item.offsetHeight / 2, moved: was !== null } : null));
  }, [current]);
  return <i ref={ref} className={`sidebar-pill${place?.moved ? ' is-moving' : ''}`} hidden={!place} style={{ top: place?.top ?? 0 }} aria-hidden />;
}
