import React, { useState } from 'react';
import axios from 'axios';
import API_BASE_URL from '../../config';
import SessionRunner from './SessionRunner';
import { LEVEL_NAMES, blockColour, dose, drillsOf, keyOf, lessonLink, minutesOf, screenPicture, planText, player, shows, withDrill } from './lessons';
import { sessionPdf } from './planPdf';

export const academyName = () => localStorage.getItem('academyName') || '';
export const fileName = title => `${title.replace(/[^A-Za-z0-9]+/g, '_').replace(/^_|_$/g, '')}.pdf`;

const plain = 'border border-gray-600 text-gray-200 rounded-xl font-bold hover:border-white transition disabled:opacity-50';

/** One thing to do: a drill, a set of sprints, a long skate or a game. Opens over the full width. */
function Drill({ drill, colour, open, onToggle, onSwap, swapping }) {
  const key = keyOf(drill);
  if (!key) {
    return (
      <li className="col-span-full flex items-center justify-between gap-4 bg-gray-800 border border-gray-700 rounded-2xl px-5 py-4">
        <div>
          <p className="font-bold text-white">{drill.name}</p>
          <p className="text-gray-400 text-sm leading-relaxed max-w-[70ch]">{drill.setup}</p>
        </div>
        <span className="text-gray-300 font-bold whitespace-nowrap">{drill.duration_min} min</span>
      </li>
    );
  }
  const game = drill.part === 'game';
  if (!open) {
    return (
      <li className="lift bg-gray-800 border border-gray-700 hover:border-gray-500 rounded-2xl overflow-hidden">
        <button onClick={onToggle} aria-expanded="false" className="w-full h-full text-left flex sm:flex-col">
          <img src={screenPicture(shows(drill))} alt="" loading="lazy" className="w-28 sm:w-full object-cover sm:h-36 flex-none bg-gray-950" style={{ objectPosition: '50% 22%' }} />
          <span className="flex-1 min-w-0 p-4">
            <span className="flex justify-between gap-3">
              <span className="font-bold text-white leading-snug">{drill.name}</span>
              <span className="text-gray-300 text-sm font-bold whitespace-nowrap">{drill.duration_min} min</span>
            </span>
            {game
              ? <span className="block text-gray-300 text-sm mt-1.5 leading-relaxed line-clamp-3">{drill.setup}</span>
              : <span className="block text-sm font-bold mt-1.5" style={{ color: colour }}>{dose(drill)}</span>}
          </span>
        </button>
      </li>
    );
  }
  return (
    <li className="col-span-full bg-gray-800 border border-gray-600 rounded-2xl overflow-hidden fade-in">
      <div className="grid lg:grid-cols-[1.25fr_1fr]">
        {game
          ? <img src={screenPicture(shows(drill))} alt="" className="w-full h-56 lg:h-full object-cover bg-gray-950" />
          : <iframe title={`${drill.name} in 3D`} src={player(shows(drill))} className="w-full h-80 lg:h-[440px] border-0 bg-gray-950" />}
        <div className="flex flex-col gap-4 p-5 lg:p-7 leading-relaxed">
          <div className="flex justify-between items-start gap-4">
            <div>
              <h4 className="text-2xl font-black text-white tracking-tight">{drill.name}</h4>
              <p className="font-bold mt-1" style={{ color: colour }}>{drill.sets ? dose(drill) : `${drill.duration_min} minutes`}</p>
            </div>
            <button onClick={onToggle} className={`${plain} px-4 py-2 text-sm`}>Close</button>
          </div>
          <p className="text-gray-200">{drill.setup}</p>
          {drill.safety && <p className="text-yellow-400">{drill.safety}</p>}
          {drill.fix?.length > 0 && (
            <ul className="flex flex-col gap-2 text-gray-300">
              {drill.fix.map(f => <li key={f.see}><span className="text-white font-bold">{f.see}:</span> {f.do}</li>)}
            </ul>
          )}
          <p className="text-gray-300"><span className="text-white font-bold">Say:</span> {drill.coaching_cue}</p>
          <div className="flex gap-2 flex-wrap mt-auto">
            {drill.lesson && (
              <a href={lessonLink(drill.lesson)} target="_blank" rel="noopener noreferrer" className="bg-indigo-600 hover:bg-indigo-500 text-white px-5 py-2.5 rounded-xl font-bold transition">
                Full lesson
              </a>
            )}
            <button onClick={onSwap} disabled={swapping} className={`${plain} px-5 py-2.5`}>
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
    <div className="grid xl:grid-cols-[340px_minmax(0,1fr)] gap-6 xl:gap-8 items-start">
      <aside className="bg-gray-800 rounded-2xl border border-gray-700 p-6 xl:sticky xl:top-6">
        <h2 className="text-2xl font-black text-white tracking-tight leading-tight">{plan.session_title}</h2>
        <p className="text-gray-400 mt-2">{LEVEL_NAMES[plan.level]}, {minutesOf(plan)} minutes</p>
        {plan.warning && <p className="text-yellow-400 text-sm mt-3 leading-relaxed">{plan.warning}</p>}
        <ol className="mt-6 grid sm:grid-cols-2 xl:grid-cols-1 gap-x-6">
          {plan.blocks.map((b, i) => (
            <li key={b.name} className="flex gap-3.5">
              <span aria-hidden="true" className="w-1.5 rounded-full flex-none my-0.5" style={{ background: blockColour(b), minHeight: 26 + b.duration_min * 1.1 }} />
              <button onClick={() => document.getElementById(`block-${i}`)?.scrollIntoView({ behavior: 'smooth', block: 'start' })}
                className="flex-1 flex justify-between items-start gap-3 text-left text-gray-200 hover:text-white pt-0.5 transition">
                <span className="font-bold">{b.name}</span><span className="text-gray-400 whitespace-nowrap">{b.duration_min} min</span>
              </button>
            </li>
          ))}
        </ol>
        <div className="flex xl:flex-col gap-2.5 flex-wrap mt-6">
          <button onClick={() => setRunning(true)} className="bg-indigo-600 hover:bg-indigo-500 text-white px-6 py-3 rounded-xl font-black transition">Start session</button>
          <button onClick={pdf} disabled={busy === 'pdf'} className={`${plain} px-5 py-3`}>{busy === 'pdf' ? 'Making the PDF' : 'Download PDF'}</button>
          <button onClick={() => window.open(`https://wa.me/?text=${encodeURIComponent(planText(plan))}`)} className={`${plain} px-5 py-3`}>Share on WhatsApp</button>
          {children}
        </div>
        {error && <p role="alert" className="text-red-400 text-sm font-bold mt-4">{error}</p>}
      </aside>

      <div className="flex flex-col gap-9 min-w-0">
        {plan.blocks.map((b, bi) => (
          <section key={b.name} id={`block-${bi}`} className="scroll-mt-6">
            <div className="flex items-end justify-between gap-4 mb-4">
              <div>
                <h3 className="font-black text-white text-xl flex items-center gap-3">
                  <span aria-hidden="true" className="w-3 h-3 rounded-full" style={{ background: blockColour(b) }} />{b.name}
                </h3>
                <p className="text-gray-400 mt-0.5">{b.objective}</p>
              </div>
              <span className="text-gray-300 font-bold whitespace-nowrap">{b.duration_min} min</span>
            </div>
            <ul className="stagger grid sm:grid-cols-2 lg:grid-cols-3 gap-4">
              {b.drills.map((d, i) => {
                const id = `${bi}-${i}`;
                return <Drill key={id} drill={d} colour={blockColour(b)} open={open === id} onToggle={() => setOpen(open === id ? null : id)} onSwap={() => swap(bi, i)} swapping={busy === 'swap'} />;
              })}
            </ul>
          </section>
        ))}

        {plan.modifications?.length > 0 && (
          <section className="bg-gray-800 rounded-2xl border border-gray-700 p-6">
            <h3 className="font-black text-white text-xl mb-3">Who does something different</h3>
            <ul className="grid md:grid-cols-2 gap-x-8 gap-y-2 text-gray-300 leading-relaxed">
              {plan.modifications.map(m => <li key={m.athlete_name}><span className="font-bold text-white">{m.athlete_name}:</span> {m.modification}</li>)}
            </ul>
          </section>
        )}
      </div>
      {running && <SessionRunner plan={plan} onClose={() => setRunning(false)} />}
    </div>
  );
}
