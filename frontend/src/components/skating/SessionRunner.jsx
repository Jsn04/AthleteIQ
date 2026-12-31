import React, { useCallback, useEffect, useRef, useState } from 'react';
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
    <div ref={top} role="dialog" aria-modal="true" aria-label={plan.session_title} className="fixed inset-0 z-[80] bg-gray-900 text-white overflow-y-auto">
      <div className="max-w-[1400px] mx-auto min-h-full flex flex-col p-4 md:p-6 gap-4">
        <div className="flex items-center gap-4">
          <div className="flex-1 flex gap-1" aria-hidden="true">
            {drills.map((_, i) => <span key={i} className={`h-1.5 flex-1 rounded-full ${i < at ? 'bg-green-500' : i === at ? 'bg-purple-500' : 'bg-gray-700'}`} />)}
          </div>
          <button onClick={onClose} className="border border-gray-600 text-gray-300 px-4 py-2 rounded-xl text-sm font-bold hover:border-white transition">Close</button>
        </div>
        <div className="grid md:grid-cols-2 xl:grid-cols-[1.4fr_1fr] gap-5 xl:gap-8 flex-1">
          <div className="rounded-2xl overflow-hidden bg-gray-800 h-[38vh] md:h-auto md:min-h-[420px]">
            {drill.sets
              ? <iframe key={shows(drill)} title={`${drill.name} in 3D`} src={player(shows(drill))} className="w-full h-full border-0" />
              : <div className="h-full flex items-center justify-center p-8 text-center text-gray-200 text-xl leading-relaxed"><p className="max-w-[46ch]">{drill.setup}{drill.safety && <span className="block text-yellow-400 text-base mt-5">{drill.safety}</span>}</p></div>}
          </div>
          <div className="flex flex-col gap-4">
            <div>
              <p className="text-gray-400 text-sm">{blockName}, {at + 1} of {drills.length}</p>
              <h2 className="text-3xl font-black tracking-tight mt-1">{drill.name}</h2>
              {drill.sets && <p className="text-purple-300 font-bold mt-1">{dose(drill)}</p>}
              {drill.sets && !drill.lesson && <p className="text-gray-300 mt-2 leading-relaxed">{drill.setup}</p>}
            </div>
            <div className={`rounded-2xl p-5 text-center border ${resting ? 'bg-blue-500/10 border-blue-500/30' : 'bg-gray-800 border-gray-700'}`} aria-live="polite">
              <p className="text-gray-300 font-bold">{!drill.sets ? 'Time' : resting ? 'Rest' : `Set ${step.set} of ${drill.sets}`}</p>
              <p className="text-6xl font-black my-2" style={{ fontVariantNumeric: 'tabular-nums' }}>
                {seconds != null ? clock(left ?? seconds) : <span className="text-3xl">{drill.work}</span>}
              </p>
              <div className="flex gap-2 justify-center flex-wrap">
                {seconds != null && (
                  <button onClick={() => setRunning(r => !r)} className="bg-purple-600 hover:bg-purple-500 px-6 py-3 rounded-xl font-black transition">
                    {running ? 'Pause' : left != null ? 'Go on' : 'Start'}
                  </button>
                )}
                <button onClick={advance} className={`px-6 py-3 rounded-xl font-black transition ${seconds == null ? 'bg-purple-600 hover:bg-purple-500' : 'border border-gray-600 hover:border-white'}`}>
                  {!drill.sets ? 'Done' : resting ? 'Skip rest' : 'Set done'}
                </button>
              </div>
            </div>
            <ul className="flex flex-col gap-1.5">
              {drill.coaching_cue.split('. ').map(c => <li key={c} className="text-lg font-bold">“{c}”</li>)}
            </ul>
            {drill.look_for && (
              <ul className="flex flex-col gap-1.5 text-gray-300 leading-relaxed">
                {drill.look_for.map(l => <li key={l}>{l}</li>)}
              </ul>
            )}
            {drill.lesson && (
              <a href={lessonLink(drill.lesson)} target="_blank" rel="noopener noreferrer" className="text-purple-300 font-bold underline underline-offset-2 self-start">
                All notes for this drill
              </a>
            )}
          </div>
        </div>
        <div className="flex gap-3 items-center">
          <button onClick={() => go(at - 1)} disabled={at === 0} className="border border-gray-600 px-5 py-3 rounded-xl font-bold disabled:opacity-30 hover:border-white transition">Back</button>
          <p className="flex-1 text-gray-400 text-sm text-right">{next ? `Next: ${next.name}` : 'Last one'}</p>
          <button onClick={() => go(at + 1)} className="border border-gray-600 px-5 py-3 rounded-xl font-bold hover:border-white transition">{next ? 'Next drill' : 'Finish'}</button>
        </div>
      </div>
    </div>
  );
}
