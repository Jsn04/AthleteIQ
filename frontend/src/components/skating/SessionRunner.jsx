import React, { useCallback, useEffect, useRef, useState } from 'react';
import Close from '../common/Close';
import { clock, dose, drillsOf, lessonLink, nextStep, player, shows } from './lessons';

/** The session on the track, one drill at a time: the 3D, what to say, and a clock for sets and rest. */
export default function SessionRunner({ plan, onClose }) {
  const drills = drillsOf(plan);
  const [at, setAt] = useState(0);
  const [step, setStep] = useState({ set: 1, phase: 'work' });
  const [left, setLeft] = useState(null);
  const [running, setRunning] = useState(false);
  const top = useRef(null);
  const { drill, blockName } = drills[at];
  const seconds = !drill.sets ? drill.duration_min * 60 : step.phase === 'work' ? drill.work_sec : drill.rest_sec;

  const go = useCallback(i => {
    if (i >= drills.length) return onClose();
    setAt(Math.max(0, i));
    setStep({ set: 1, phase: 'work' });
    setRunning(false);
    setLeft(null);
    top.current?.scrollTo?.(0, 0);
  }, [drills.length, onClose]);

  const advance = useCallback(() => {
    const next = nextStep(step, drill);
    if (next.done) return go(at + 1);
    setStep(next);
    setLeft(null);
    // The rest starts by itself. The next set waits for the coach.
    setRunning(next.phase === 'rest');
  }, [step, drill, go, at]);

  useEffect(() => {
    if (!running || seconds == null) return undefined;
    const end = Date.now() + (left ?? seconds) * 1000;
    const t = setInterval(() => {
      const now = Math.max(0, Math.ceil((end - Date.now()) / 1000));
      setLeft(now);
      if (now === 0) {
        clearInterval(t);
        navigator.vibrate?.(400);
        advance();
      }
    }, 250);
    return () => clearInterval(t);
    // [left] is only where the clock starts from.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [running, seconds, advance]);

  useEffect(() => {
    const key = e => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', key);
    const before = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => { document.removeEventListener('keydown', key); document.body.style.overflow = before; };
  }, [onClose]);

  const resting = step.phase === 'rest';
  const next = drills[at + 1]?.drill;

  return (
    <div ref={top} role="dialog" aria-modal="true" aria-label={plan.session_title} className="fixed inset-0 z-[80] bg-paper text-ink overflow-y-auto">
      <div className="max-w-[1480px] mx-auto min-h-full flex flex-col px-5 py-4 md:p-6 gap-6">
        <div className="flex items-center gap-4">
          <div className="flex-1 flex gap-1" aria-hidden="true">
            {drills.map((_, i) => <span key={i} className={`h-1 flex-1 rounded-full transition-colors ${i < at ? 'bg-soft' : i === at ? 'bg-ink' : 'bg-line'}`} />)}
          </div>
          <Close onClick={onClose} className="!m-0" />
        </div>
        <div className="grid md:grid-cols-2 xl:grid-cols-[1.4fr_1fr] gap-6 flex-1">
          <div className="rounded-2xl overflow-hidden border border-line h-[38vh] md:h-auto md:min-h-[420px]">
            {drill.sets
              ? <iframe key={shows(drill)} title={`${drill.name} in 3D`} src={player(shows(drill))} className="w-full h-full border-0" />
              : <div className="h-full flex items-center justify-center p-6 text-center text-ink t-body"><p className="max-w-[32rem]">{drill.setup}{drill.safety && <span className="block text-easy t-body mt-6">{drill.safety}</span>}</p></div>}
          </div>
          <div className="flex flex-col gap-4">
            <div>
              <p className="text-soft t-label">{blockName}, {at + 1} of {drills.length}</p>
              <h2 className="t-title mt-1">{drill.name}</h2>
              {drill.sets && <p className="text-ink font-semibold mt-1">{dose(drill)}</p>}
              {drill.sets && !drill.lesson && <p className="text-soft mt-2">{drill.setup}</p>}
            </div>
            <div className={`rounded-2xl p-6 text-center border transition-colors ${resting ? 'border-ink' : 'border-line'}`} aria-live="polite">
              <p className="font-semibold">{!drill.sets ? 'Time' : resting ? 'Rest' : `Set ${step.set} of ${drill.sets}`}</p>
              <p className={`tabular-nums my-4 ${seconds != null ? 't-figure' : 't-sub'}`}>
                {seconds != null ? clock(left ?? seconds) : drill.work}
              </p>
              <div className="flex gap-2 justify-center flex-wrap">
                {seconds != null && (
                  <button type="button" onClick={() => setRunning(r => !r)} className="btn min-w-[112px]">
                    {running ? 'Pause' : left != null ? 'Go on' : 'Start'}
                  </button>
                )}
                <button type="button" onClick={advance} className={seconds == null ? 'btn' : 'btn-line'}>
                  {!drill.sets ? 'Done' : resting ? 'Skip rest' : 'Set done'}
                </button>
              </div>
            </div>
            <ul className="flex flex-col gap-2">
              {drill.coaching_cue.split('. ').map(c => <li key={c} className="t-body font-semibold">“{c}”</li>)}
            </ul>
            {drill.look_for && (
              <ul className="flex flex-col gap-2 text-soft">
                {drill.look_for.map(l => <li key={l}>{l}</li>)}
              </ul>
            )}
            {drill.lesson && (
              <a href={lessonLink(drill.lesson)} target="_blank" rel="noopener noreferrer" className="text-ink font-semibold underline underline-offset-4 hover:text-soft self-start">
                All notes for this drill
              </a>
            )}
          </div>
        </div>
        <div className="flex gap-4 items-center">
          <button type="button" onClick={() => go(at - 1)} disabled={at === 0} className="btn-line">Back</button>
          <p className="flex-1 text-soft t-label text-right">{next ? `Next: ${next.name}` : 'Last one'}</p>
          <button type="button" onClick={() => go(at + 1)} className="btn-line">{next ? 'Next drill' : 'Finish'}</button>
        </div>
      </div>
    </div>
  );
}
