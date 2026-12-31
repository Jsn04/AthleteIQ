import React, { useState } from 'react';
import axios from 'axios';
import API_BASE_URL from '../../config';
import SessionRunner from './SessionRunner';
import { LEVEL_NAMES, dose, drillsOf, lessonLink, minutesOf, screenPicture, planText, player, withDrill } from './lessons';
import { sessionPdf } from './planPdf';

const COLOURS = ['#f97316', '#3b82f6', '#a855f7', '#22c55e', '#eab308', '#14b8a6'];

export const academyName = () => localStorage.getItem('academyName') || '';
export const fileName = title => `${title.replace(/[^A-Za-z0-9]+/g, '_').replace(/^_|_$/g, '')}.pdf`;

function Drill({ drill, open, onToggle, onSwap, swapping }) {
  if (!drill.lesson) {
    return (
      <li className="flex items-center justify-between gap-4 bg-gray-700/40 rounded-xl px-4 py-3">
        <div>
          <p className="font-bold text-white">{drill.name}</p>
          <p className="text-gray-400 text-sm leading-relaxed">{drill.setup}</p>
        </div>
        <span className="text-gray-300 text-sm font-bold whitespace-nowrap">{drill.duration_min} min</span>
      </li>
    );
  }
  return (
    <li className="bg-gray-700/40 rounded-xl overflow-hidden">
      <button onClick={onToggle} aria-expanded={open} className="w-full flex items-center gap-3 sm:gap-4 text-left p-3 hover:bg-gray-700/70 transition">
        <img src={screenPicture(drill.lesson)} alt="" loading="lazy" className="w-20 h-16 sm:w-24 sm:h-20 object-cover rounded-lg bg-gray-600 flex-none" />
        <span className="flex-1 min-w-0">
          <span className="block font-bold text-white">{drill.name}</span>
          <span className="block text-purple-300 text-sm font-bold mt-0.5">{dose(drill)}</span>
        </span>
        <span className="text-gray-300 text-sm font-bold whitespace-nowrap">{drill.duration_min} min</span>
        <span aria-hidden="true" className={`text-gray-400 transition-transform ${open ? 'rotate-180' : ''}`}>▾</span>
      </button>
      {open && (
        <div className="grid md:grid-cols-2 gap-5 p-4 pt-2">
          <iframe title={`${drill.name} in 3D`} src={player(drill.lesson)} className="w-full h-72 md:h-80 border-0 rounded-xl bg-gray-600" />
          <div className="flex flex-col gap-3 text-sm leading-relaxed">
            <p className="text-gray-300">{drill.setup}</p>
            {drill.safety && <p className="text-yellow-400">{drill.safety}</p>}
            <ul className="flex flex-col gap-1.5 text-gray-300">
              {drill.fix.map(f => <li key={f.see}><span className="text-white font-bold">{f.see}:</span> {f.do}</li>)}
            </ul>
            <div className="flex gap-2 flex-wrap mt-1">
              <a href={lessonLink(drill.lesson)} target="_blank" rel="noopener noreferrer" className="bg-purple-600 hover:bg-purple-500 text-white px-4 py-2 rounded-xl font-bold transition">
                Full lesson
              </a>
              <button onClick={onSwap} disabled={swapping} className="border border-gray-500 text-gray-200 px-4 py-2 rounded-xl font-bold hover:border-white transition disabled:opacity-50">
                {swapping ? 'Looking' : 'Swap for another drill'}
              </button>
            </div>
          </div>
        </div>
      )}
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
        lesson: old.lesson, level: plan.level, minutes: old.duration_min,
        used: drillsOf(plan).map(x => x.drill.lesson).filter(Boolean),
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
    <div className="flex flex-col gap-5">
      <div className="bg-gray-800 rounded-2xl border border-gray-700 p-5">
        <h2 className="text-2xl font-black text-white tracking-tight">{plan.session_title}</h2>
        <p className="text-gray-400 mt-1">{LEVEL_NAMES[plan.level]}, {minutesOf(plan)} minutes. {plan.coach_note}</p>
        {plan.warning && <p className="text-yellow-400 text-sm mt-3">{plan.warning}</p>}
        <div className="flex gap-1 h-3 mt-5" aria-hidden="true">
          {plan.blocks.map((b, i) => <span key={b.name} className="rounded-full" style={{ flex: b.duration_min, background: COLOURS[i % COLOURS.length] }} />)}
        </div>
        <div className="flex gap-x-5 gap-y-1 mt-3 flex-wrap text-sm text-gray-300">
          {plan.blocks.map((b, i) => (
            <span key={b.name} className="flex items-center gap-2">
              <span aria-hidden="true" className="w-2.5 h-2.5 rounded-full" style={{ background: COLOURS[i % COLOURS.length] }} />{b.name}, {b.duration_min} min
            </span>
          ))}
        </div>
        <div className="flex gap-3 flex-wrap mt-6">
          <button onClick={() => setRunning(true)} className="bg-purple-600 hover:bg-purple-500 text-white px-6 py-3 rounded-xl font-black transition">Start session</button>
          <button onClick={pdf} disabled={busy === 'pdf'} className="border border-gray-600 text-gray-200 px-5 py-3 rounded-xl font-bold hover:border-white transition disabled:opacity-50">
            {busy === 'pdf' ? 'Making the PDF' : 'Download PDF'}
          </button>
          <button onClick={() => window.open(`https://wa.me/?text=${encodeURIComponent(planText(plan))}`)} className="border border-gray-600 text-gray-200 px-5 py-3 rounded-xl font-bold hover:border-white transition">
            Share on WhatsApp
          </button>
          {children}
        </div>
        {error && <p role="alert" className="text-red-400 text-sm font-bold mt-4">{error}</p>}
      </div>

      {plan.blocks.map((b, bi) => (
        <section key={b.name} className="bg-gray-800 rounded-2xl border border-gray-700 p-4 md:p-5">
          <div className="flex items-baseline justify-between gap-3 mb-3">
            <h3 className="font-black text-white text-lg flex items-center gap-2.5">
              <span aria-hidden="true" className="w-3 h-3 rounded-full" style={{ background: COLOURS[bi % COLOURS.length] }} />{b.name}
            </h3>
            <span className="text-gray-300 font-bold text-sm">{b.duration_min} min</span>
          </div>
          <ul className="flex flex-col gap-2.5">
            {b.drills.map((d, i) => {
              const id = `${bi}-${i}`;
              return <Drill key={id} drill={d} open={open === id} onToggle={() => setOpen(open === id ? null : id)} onSwap={() => swap(bi, i)} swapping={busy === 'swap'} />;
            })}
          </ul>
        </section>
      ))}

      {plan.modifications?.length > 0 && (
        <section className="bg-gray-800 rounded-2xl border border-gray-700 p-5">
          <h3 className="font-black text-white text-lg mb-3">Who does something different</h3>
          <ul className="flex flex-col gap-2 text-sm text-gray-300 leading-relaxed">
            {plan.modifications.map(m => <li key={m.athlete_name}><span className="font-bold text-white">{m.athlete_name}:</span> {m.modification}</li>)}
          </ul>
        </section>
      )}
      {running && <SessionRunner plan={plan} onClose={() => setRunning(false)} />}
    </div>
  );
}
