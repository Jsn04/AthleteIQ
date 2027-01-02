import React, { useState } from 'react';
import axios from 'axios';
import API_BASE_URL from '../../config';
import Close from '../common/Close';
import SessionRunner from './SessionRunner';
import { LEVEL_NAMES, blockColour, dose, drillsOf, keyOf, lessonLink, minutesOf, screenPicture, planText, player, shows, withDrill } from './lessons';
import { sessionPdf } from './planPdf';

export const academyName = () => localStorage.getItem('academyName') || '';
export const fileName = title => `${title.replace(/[^A-Za-z0-9]+/g, '_').replace(/^_|_$/g, '')}.pdf`;

/** One thing to do: a drill, a set of sprints, a long skate or a game. Opens over the full width. */
function Drill({ drill, open, onToggle, onSwap, swapping }) {
  const key = keyOf(drill);
  if (!key) {
    return (
      <li className="col-span-full flex items-start justify-between gap-6 border-t border-line pt-4">
        <div>
          <p className="font-semibold text-ink">{drill.name}</p>
          <p className="text-soft t-label mt-1 max-w-[40rem]">{drill.setup}</p>
        </div>
        <span className="text-soft font-semibold whitespace-nowrap">{drill.duration_min} min</span>
      </li>
    );
  }
  const game = drill.part === 'game';
  if (!open) {
    return (
      <li className="border border-line hover:border-soft transition-colors rounded-2xl overflow-hidden">
        <button type="button" onClick={onToggle} aria-expanded="false" className="w-full h-full text-left flex sm:flex-col">
          <img src={screenPicture(shows(drill))} alt="" loading="lazy" className="w-28 sm:w-full object-cover sm:h-36 flex-none" style={{ objectPosition: '50% 22%' }} />
          <span className="flex-1 min-w-0 p-4">
            <span className="flex justify-between gap-4">
              <span className="font-semibold text-ink">{drill.name}</span>
              <span className="text-soft t-label font-semibold whitespace-nowrap">{drill.duration_min} min</span>
            </span>
            {game
              ? <span className="block text-soft t-label mt-2 line-clamp-3">{drill.setup}</span>
              : <span className="block t-label font-semibold mt-1">{dose(drill)}</span>}
          </span>
        </button>
      </li>
    );
  }
  return (
    <li className="col-span-full border border-edge rounded-2xl overflow-hidden fade-in">
      <div className="grid lg:grid-cols-[1.25fr_1fr]">
        {game
          ? <img src={screenPicture(shows(drill))} alt="" className="w-full h-56 lg:h-full object-cover" />
          : <iframe title={`${drill.name} in 3D`} src={player(shows(drill))} className="w-full h-80 lg:h-full lg:min-h-[440px] border-0" />}
        <div className="flex flex-col gap-4 p-4 sm:p-6">
          <div className="flex justify-between items-start gap-4">
            <div>
              <h4 className="t-sub">{drill.name}</h4>
              <p className="font-semibold mt-1">{drill.sets ? dose(drill) : `${drill.duration_min} minutes`}</p>
            </div>
            <Close onClick={onToggle} />
          </div>
          <p className="text-ink">{drill.setup}</p>
          {drill.safety && <p className="text-easy">{drill.safety}</p>}
          {drill.fix?.length > 0 && (
            <ul className="flex flex-col gap-2 text-soft">
              {drill.fix.map(f => <li key={f.see}><span className="text-ink font-semibold">{f.see}:</span> {f.do}</li>)}
            </ul>
          )}
          <p><span className="font-semibold">Say:</span> {drill.coaching_cue}</p>
          <div className="flex gap-2 flex-wrap mt-auto">
            {drill.lesson && (
              <a href={lessonLink(drill.lesson)} target="_blank" rel="noopener noreferrer" className="btn">
                Full lesson
              </a>
            )}
            <button type="button" onClick={onSwap} disabled={swapping} className="btn-line">
              {swapping ? 'Looking' : game ? 'Another game' : 'Swap for another one'}
            </button>
          </div>
        </div>
      </div>
    </li>
  );
}

/** One skating session the coach can open, change, print and run. [onChange] gets the plan after a swap. */
export default function SkatingSession({ plan, onChange, children }) {
  const [open, setOpen] = useState(null);
  const [running, setRunning] = useState(false);
  const [busy, setBusy] = useState('');
  const [error, setError] = useState('');

  const swap = async (block, i) => {
    const old = plan.blocks[block].drills[i];
    setBusy('swap');
    setError('');
    try {
      const { data } = await axios.post(`${API_BASE_URL}/session-planner/swap`, {
        lesson: keyOf(old), level: plan.level, minutes: old.duration_min,
        used: drillsOf(plan).map(x => keyOf(x.drill)).filter(Boolean),
      });
      if (data.status === 'success') onChange(withDrill(plan, block, i, data.drill));
      else setError(data.message);
    } catch {
      setError('That did not work. Check your connection and try again.');
    }
    setBusy('');
  };

  const pdf = async () => {
    setBusy('pdf');
    setError('');
    try {
      (await sessionPdf(plan, { academy: academyName() })).save(fileName(plan.session_title));
    } catch (e) {
      console.error('Session PDF failed:', e);
      setError('The PDF could not be made. Try again.');
    }
    setBusy('');
  };

  return (
    <div className="grid grid-cols-1 xl:grid-cols-12 gap-x-6 gap-y-12 items-start">
      <aside className="xl:col-span-4 rounded-2xl border border-line p-4 sm:p-6 xl:sticky xl:top-6">
        <h2 className="t-sub">{plan.session_title}</h2>
        <p className="text-soft mt-2">{LEVEL_NAMES[plan.level]}, {minutesOf(plan)} minutes</p>
        {plan.warning && <p className="text-easy t-label mt-4">{plan.warning}</p>}
        <ol className="mt-6 grid sm:grid-cols-2 xl:grid-cols-1 gap-x-6">
          {plan.blocks.map((b, i) => (
            <li key={b.name} className="flex gap-4">
              <span aria-hidden="true" className="w-1 rounded-full flex-none my-[2px]" style={{ background: blockColour(b), minHeight: 26 + b.duration_min * 1.1 }} />
              <button type="button" onClick={() => document.getElementById(`block-${i}`)?.scrollIntoView({ behavior: 'smooth', block: 'start' })}
                className="flex-1 flex justify-between items-start gap-4 text-left hover:text-soft">
                <span className="font-semibold">{b.name}</span><span className="text-soft whitespace-nowrap">{b.duration_min} min</span>
              </button>
            </li>
          ))}
        </ol>
        <div className="flex xl:flex-col gap-2 flex-wrap mt-6">
          <button type="button" onClick={() => setRunning(true)} className="btn">Start session</button>
          <button type="button" onClick={pdf} disabled={busy === 'pdf'} className="btn-line">{busy === 'pdf' ? 'Making the PDF' : 'Download PDF'}</button>
          <button type="button" onClick={() => window.open(`https://wa.me/?text=${encodeURIComponent(planText(plan))}`)} className="btn-line">Share on WhatsApp</button>
          {children}
        </div>
        {error && <p role="alert" className="text-rest t-label font-semibold mt-4">{error}</p>}
      </aside>

      <div className="xl:col-span-8 space-y-12 min-w-0">
        {plan.blocks.map((b, bi) => (
          <section key={b.name} id={`block-${bi}`} className="scroll-mt-6">
            <div className="flex items-end justify-between gap-4 mb-4">
              <div>
                <h3 className="t-sub">
                  {b.name}
                </h3>
                <p className="text-soft t-label mt-1">{b.objective}</p>
              </div>
              <span className="text-soft font-semibold whitespace-nowrap">{b.duration_min} min</span>
            </div>
            <ul className="stagger grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
              {b.drills.map((d, i) => {
                const id = `${bi}-${i}`;
                return <Drill key={id} drill={d} open={open === id} onToggle={() => setOpen(open === id ? null : id)} onSwap={() => swap(bi, i)} swapping={busy === 'swap'} />;
              })}
            </ul>
          </section>
        ))}

        {plan.modifications?.length > 0 && (
          <section className="border-t border-line pt-6">
            <h3 className="t-sub mb-4">Who does something different</h3>
            <ul className="grid md:grid-cols-2 gap-x-6 gap-y-2 text-soft">
              {plan.modifications.map(m => <li key={m.athlete_name}><span className="font-semibold text-ink">{m.athlete_name}:</span> {m.modification}</li>)}
            </ul>
          </section>
        )}
      </div>
      {running && <SessionRunner plan={plan} onClose={() => setRunning(false)} />}
    </div>
  );
}
