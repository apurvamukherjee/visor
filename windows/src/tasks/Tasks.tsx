import { useEffect, useMemo, useRef, useState } from 'react';
import icon from '../../src-tauri/icons/128x128.png';
import { openTarget, report, useSystem } from '../native';
import { SidebarPill } from '../settings/SidebarPill';
import { useSettings } from '../settings/store';
import { deadlineFor, firstUrl, groups, LISTS, listOf, MARKS, PRESETS, presetDate, shortLabel, todayProgress, type ListId, type Preset } from './lists';
import { parseQuick } from './quick';
import { queue, type Priority, type Task } from './queue';
import { useTasks } from './store';
import './Tasks.css';

const PRIORITIES: { id: Priority; label: string }[] = [
  { id: 'high', label: 'High' },
  { id: 'medium', label: 'Medium' },
  { id: 'low', label: 'Low' },
];

// datetime-local speaks local wall time with no zone, so the offset is applied by hand both ways.
const toInput = (ms: number | null) => {
  if (ms === null) return '';
  const d = new Date(ms);
  return new Date(ms - d.getTimezoneOffset() * 60_000).toISOString().slice(0, 16);
};
const fromInput = (value: string) => (value ? new Date(value).getTime() : null);

// How long a ticked task shows its check before it moves to Completed, as on the Mac.
const SETTLE_MS = 650;
const UNDO_MS = 5000;
const DRAG_TYPE = 'application/x-visor-task';

/** Re-renders each minute, so "Overdue" and the Today count move on their own. */
function useNow() {
  const [now, setNow] = useState(Date.now);
  useEffect(() => {
    const id = setInterval(() => setNow(Date.now()), 30_000);
    return () => clearInterval(id);
  }, []);
  return now;
}

interface Undo {
  label: string;
  task: Task;
}
let undoTimer: ReturnType<typeof setTimeout> | undefined;

function Sidebar({
  list,
  onPick,
  counts,
  progress,
  dropInto,
}: {
  list: ListId;
  onPick: (l: ListId) => void;
  counts: Record<ListId, number>;
  progress: { done: number; total: number };
  dropInto: (id: string, l: ListId) => void;
}) {
  const [over, setOver] = useState<ListId | null>(null);
  return (
    <nav className="sidebar tasks-sidebar" aria-label="Lists">
      <SidebarPill current={list} />
      <div className="sidebar-app">
        <img src={icon} width={28} height={28} alt="" />
        <span>
          Tasks<small>Visor</small>
        </span>
      </div>
      {LISTS.map((l, i) => (
        <button
          key={l.id}
          className={`sidebar-item list-item is-${l.id}${over === l.id ? ' is-drop' : ''}`}
          aria-current={list === l.id ? 'page' : undefined}
          title={`Ctrl+${i + 1}`}
          onClick={() => onPick(l.id)}
          onDragOver={(e) => {
            if (l.id === 'completed' || !e.dataTransfer.types.includes(DRAG_TYPE)) return;
            e.preventDefault();
            e.dataTransfer.dropEffect = 'move';
            setOver(l.id);
          }}
          onDragLeave={() => setOver(null)}
          onDrop={(e) => {
            setOver(null);
            const id = e.dataTransfer.getData(DRAG_TYPE);
            if (id) dropInto(id, l.id);
          }}
        >
          <span className={`list-dot is-${l.id}`} aria-hidden />
          {l.title}
          {counts[l.id] > 0 && l.id !== 'completed' && <span className="list-count">{counts[l.id]}</span>}
          {l.id === 'today' && progress.total > 0 && (
            <span className="list-progress" aria-label={`${progress.done} of ${progress.total} done today`}>
              <span style={{ width: `${(100 * progress.done) / progress.total}%` }} />
            </span>
          )}
        </button>
      ))}
    </nav>
  );
}

// What the text and a picked preset come to at `now`.
function read(text: string, preset: Preset | null, list: ListId, now: number) {
  const parsed = parseQuick(text, now, { dates: preset === null });
  const deadline = preset ? presetDate(preset, now) : (parsed.deadline ?? (list === 'completed' ? null : deadlineFor(list, now)));
  return { ...parsed, deadline, priority: parsed.priority ?? 'medium', typed: parsed.priority !== null };
}

function QuickAdd({ list, now, inputRef }: { list: ListId; now: number; inputRef: React.RefObject<HTMLInputElement | null> }) {
  const add = useTasks((s) => s.add);
  const [text, setText] = useState('');
  const [preset, setPreset] = useState<Preset | null>(null);
  // The preview reads at the window's minute; the task itself at the moment it's added.
  const parsed = read(text, preset, list, now);
  const { deadline, priority } = parsed;
  const submit = () => {
    const entry = read(text, preset, list, Date.now());
    const title = entry.title.trim();
    if (!title) return;
    // The island's tasks panel ships off; a first task with nowhere to show reads as broken.
    if (useTasks.getState().tasks.length === 0) useSettings.getState().set({ showTasks: true });
    add({ title, priority: entry.priority, deadline: entry.deadline });
    setText('');
    setPreset(null);
  };
  return (
    <form
      className="quick-add"
      onSubmit={(e) => {
        e.preventDefault();
        submit();
      }}
    >
      <div className="quick-field">
        <span className="quick-plus" aria-hidden>
          +
        </span>
        <input
          ref={inputRef}
          type="text"
          placeholder='Add a task, like "call bank tomorrow 5pm !!"'
          aria-label="New task"
          autoFocus
          value={text}
          onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Escape') {
              setText('');
              setPreset(null);
            }
          }}
        />
      </div>
      <div className={`quick-preview${text.trim() ? ' is-shown' : ''}`} aria-live="polite">
        {deadline !== null && <span className="chip is-date">{shortLabel(deadline, now)}</span>}
        {parsed.typed ? <span className={`chip is-${priority}`}>{PRIORITIES.find((p) => p.id === priority)?.label}</span> : null}
        <span className="quick-presets">
          {PRESETS.map((p) => (
            <button type="button" key={p.id} className={`chip is-preset${preset === p.id ? ' is-on' : ''}`} onClick={() => setPreset(preset === p.id ? null : p.id)}>
              {p.title}
            </button>
          ))}
        </span>
      </div>
    </form>
  );
}

function DueMenu({ task, onClose }: { task: Task; onClose: () => void }) {
  const update = useTasks((s) => s.update);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const away = (e: PointerEvent) => {
      if (!ref.current?.contains(e.target as Node)) onClose();
    };
    const esc = (e: KeyboardEvent) => e.key === 'Escape' && onClose();
    document.addEventListener('pointerdown', away);
    document.addEventListener('keydown', esc);
    return () => {
      document.removeEventListener('pointerdown', away);
      document.removeEventListener('keydown', esc);
    };
  }, [onClose]);
  const set = (deadline: number | null) => {
    update(task.id, { deadline });
    onClose();
  };
  return (
    <div className="popover due-menu" ref={ref} role="menu">
      {PRESETS.map((p) => (
        <button key={p.id} role="menuitem" onClick={() => set(presetDate(p.id, Date.now()))}>
          {p.title}
        </button>
      ))}
      <label className="due-custom">
        <input
          type="datetime-local"
          aria-label="Due"
          defaultValue={toInput(task.deadline)}
          onChange={(e) => !e.target.validity.badInput && e.target.value && update(task.id, { deadline: fromInput(e.target.value) })}
        />
      </label>
      {task.deadline !== null && (
        <button role="menuitem" className="is-quiet" onClick={() => set(null)}>
          No date
        </button>
      )}
      <div className="due-priority" role="group" aria-label="Priority">
        {PRIORITIES.map((p) => (
          <button key={p.id} className={`chip is-${p.id}${task.priority === p.id ? ' is-on' : ''}`} onClick={() => update(task.id, { priority: p.id })}>
            {p.label}
          </button>
        ))}
      </div>
    </div>
  );
}

function Row({ task, now, onDone, onDelete }: { task: Task; now: number; onDone: (t: Task) => void; onDelete: (t: Task) => void }) {
  const update = useTasks((s) => s.update);
  const [settling, setSettling] = useState(false);
  const [menu, setMenu] = useState(false);
  const [notes, setNotes] = useState(false);
  const done = task.completedAt !== null;
  const link = firstUrl(task.notes);
  const overdue = !done && task.deadline !== null && task.deadline < now;

  const tick = () => {
    if (done) return update(task.id, { completedAt: null });
    setSettling(true);
    setTimeout(() => onDone(task), SETTLE_MS);
  };

  return (
    <div
      className={`task-row is-${task.priority}${settling || done ? ' is-done' : ''}${settling ? ' is-settling' : ''}`}
      tabIndex={0}
      draggable={!done}
      onDragStart={(e) => {
        e.dataTransfer.setData(DRAG_TYPE, task.id);
        e.dataTransfer.effectAllowed = 'move';
      }}
      onKeyDown={(e) => {
        if (e.target !== e.currentTarget) return;
        if (e.key === ' ') {
          e.preventDefault();
          tick();
        } else if (e.key === 'Delete' || e.key === 'Backspace') onDelete(task);
        else if (e.key === 'Enter') e.currentTarget.querySelector<HTMLInputElement>('.task-title')?.focus();
      }}
    >
      <button className="task-check" aria-label={done ? `Not done: ${task.title}` : `Done: ${task.title}`} onClick={tick}>
        <svg viewBox="0 0 16 16" aria-hidden>
          <path d="M4 8.4l2.6 2.6L12 5.4" />
        </svg>
      </button>
      <div className="task-main">
        <div className="task-line">
          {MARKS[task.priority] && <span className="task-mark">{MARKS[task.priority]}</span>}
          <input
            type="text"
            className="task-title"
            aria-label="Title"
            defaultValue={task.title}
            readOnly={done}
            onKeyDown={(e) => {
              if (e.key === 'Enter' || e.key === 'Escape') e.currentTarget.closest<HTMLElement>('.task-row')?.focus();
            }}
            onBlur={(e) => {
              const title = e.target.value.trim();
              if (!title) e.target.value = task.title;
              else if (title !== task.title) update(task.id, { title });
            }}
          />
        </div>
        {(notes || task.notes) && (
          <textarea
            className={`task-notes${notes ? ' is-open' : ''}`}
            placeholder="Notes"
            aria-label="Notes"
            rows={notes ? 3 : 1}
            defaultValue={task.notes ?? ''}
            autoFocus={notes && !task.notes}
            onFocus={() => setNotes(true)}
            onBlur={(e) => {
              setNotes(false);
              const value = e.target.value.trim();
              if (value !== (task.notes ?? '')) update(task.id, { notes: value || undefined });
            }}
          />
        )}
      </div>
      <div className="task-tools">
        {link && (
          <button className="task-icon" aria-label="Open link" title={link} onClick={() => openTarget(link).catch(report)}>
            ↗
          </button>
        )}
        {!done && !task.notes && !notes && (
          <button className="task-icon is-hover" aria-label="Add notes" onClick={() => setNotes(true)}>
            ✎
          </button>
        )}
        {!done && (
          <span className="due-anchor">
            <button
              className={`chip is-date${overdue ? ' is-overdue' : ''}${task.deadline === null ? ' is-empty is-hover' : ''}`}
              aria-haspopup="menu"
              aria-expanded={menu}
              onClick={() => setMenu(!menu)}
            >
              {task.deadline === null ? 'Add date' : shortLabel(task.deadline, now)}
            </button>
            {menu && <DueMenu task={task} onClose={() => setMenu(false)} />}
          </span>
        )}
        <button className="task-icon is-hover" aria-label={`Delete ${task.title}`} onClick={() => onDelete(task)}>
          ✕
        </button>
      </div>
    </div>
  );
}

const EMPTY: Record<ListId, [string, string]> = {
  inbox: ['Inbox zero', 'Tasks without a date land here.'],
  today: ['Nothing left today', 'Enjoy the rest of it.'],
  upcoming: ['Nothing coming up', 'Tasks dated after today show here.'],
  completed: ['Nothing finished yet', 'Ticked tasks move here.'],
};

export function Tasks() {
  const accent = useSystem((s) => s.accent);
  const { tasks, update, remove, complete, restore, clearCompleted } = useTasks();
  const [list, setList] = useState<ListId>('today');
  const [undo, setUndo] = useState<Undo | null>(null);
  const addRef = useRef<HTMLInputElement>(null);
  const now = useNow();

  const counts = useMemo(() => {
    const c: Record<ListId, number> = { inbox: 0, today: 0, upcoming: 0, completed: 0 };
    for (const t of tasks) c[listOf(t, now)]++;
    return c;
  }, [tasks, now]);
  const shown = useMemo(() => {
    if (list === 'completed') return tasks.filter((t) => t.completedAt !== null).sort((a, b) => (b.completedAt ?? 0) - (a.completedAt ?? 0));
    const open = queue(tasks).filter((t) => listOf(t, now) === list);
    // Upcoming reads by date, the others by the island's own order.
    return list === 'upcoming' ? open.sort((a, b) => (a.deadline ?? 0) - (b.deadline ?? 0)) : open;
  }, [tasks, list, now]);

  const offerUndo = (label: string, task: Task) => {
    clearTimeout(undoTimer);
    setUndo({ label, task });
    undoTimer = setTimeout(() => setUndo(null), UNDO_MS);
  };
  const onDone = (t: Task) => {
    complete(t.id);
    offerUndo('Completed', t);
  };
  const onDelete = (t: Task) => {
    remove(t.id);
    offerUndo('Deleted', t);
  };

  useEffect(() => {
    const keys = (e: KeyboardEvent) => {
      if (!e.ctrlKey || e.altKey) return;
      const n = Number(e.key);
      const picked = LISTS[n - 1];
      if (picked) {
        e.preventDefault();
        setList(picked.id);
      } else if (e.key.toLowerCase() === 'n') {
        e.preventDefault();
        addRef.current?.focus();
      } else if (e.key.toLowerCase() === 'z' && undo) {
        e.preventDefault();
        restore(undo.task);
        setUndo(null);
      }
    };
    window.addEventListener('keydown', keys);
    return () => window.removeEventListener('keydown', keys);
  }, [undo, restore]);

  const title = LISTS.find((l) => l.id === list)?.title ?? '';
  const sections = groups(shown, list, now);
  const progress = todayProgress(tasks, now);

  return (
    <div className="settings tasks-window" style={{ '--accent': accent } as React.CSSProperties}>
      <Sidebar
        list={list}
        onPick={setList}
        counts={counts}
        progress={progress}
        dropInto={(id, l) => {
          if (l !== 'completed') update(id, { deadline: deadlineFor(l, Date.now()), completedAt: null });
        }}
      />
      <main className="pane tasks-pane" key={list}>
        <header className="tasks-header">
          <h1>{title}</h1>
          {list === 'today' && progress.total > 0 && (
            <p>
              {progress.done} of {progress.total} done
            </p>
          )}
          {list === 'completed' && counts.completed > 0 && (
            <button className="button" onClick={clearCompleted}>
              Clear completed
            </button>
          )}
        </header>
        {list !== 'completed' && <QuickAdd list={list} now={now} inputRef={addRef} />}
        {sections.length === 0 ? (
          <div className="tasks-empty">
            <strong>{EMPTY[list][0]}</strong>
            <span>{EMPTY[list][1]}</span>
          </div>
        ) : (
          sections.map((g) => (
            <section className="task-group" key={g.id}>
              {g.title && (
                <h3>
                  {g.title}
                  {g.id === 'overdue' && (
                    <button className="link-button" onClick={() => g.tasks.forEach((t) => update(t.id, { deadline: presetDate('laterToday', Date.now()) }))}>
                      Move to Today
                    </button>
                  )}
                </h3>
              )}
              <div className="task-list">
                {g.tasks.map((t) => (
                  <Row key={t.id} task={t} now={now} onDone={onDone} onDelete={onDelete} />
                ))}
              </div>
            </section>
          ))
        )}
      </main>
      <div className={`toast${undo ? ' is-shown' : ''}`} role="status">
        {undo && (
          <>
            <span>
              {undo.label} “{undo.task.title}”
            </span>
            <button
              onClick={() => {
                restore(undo.task);
                setUndo(null);
              }}
            >
              Undo
            </button>
          </>
        )}
      </div>
    </div>
  );
}
