import React, { useState } from 'react';
import SkatingSession, { academyName } from './SkatingSession';
import { LEVEL_NAMES, blockColour, minutesOf, weekText } from './lessons';
import { weekPdf } from './planPdf';

/** Monday to Sunday. Tap a day to open its sessions. */
export default function SkatingWeek({ week, onChange, onReset }) {
  const [day, setDay] = useState(Math.max(0, week.days.findIndex(d => d.sessions.length)));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const today = week.days[day];

  const pdf = async () => {
    setBusy(true);
    setError('');
    try {
      (await weekPdf(week, { academy: academyName() })).save('Week_plan.pdf');
    } catch (e) {
      console.error('Week PDF failed:', e);
      setError('The PDF could not be made. Try again.');
    }
    setBusy(false);
  };

  const change = (i, plan) => onChange({
    ...week,
    days: week.days.map((d, di) => (di !== day ? d : { ...d, sessions: d.sessions.map((s, si) => (si === i ? plan : s)) })),
  });

  return (
    <div className="flex flex-col gap-6">
      <div className="bg-gray-800 rounded-2xl border border-gray-700 p-5 md:p-7">
        <div className="flex justify-between items-start gap-4 flex-wrap">
          <div>
            <h2 className="text-2xl font-black text-white tracking-tight">{week.title}</h2>
            <p className="text-gray-400 mt-1 max-w-3xl">{LEVEL_NAMES[week.level]}. {week.note}</p>
          </div>
          <div className="flex gap-2 flex-wrap">
            <button onClick={pdf} disabled={busy} className="bg-indigo-600 hover:bg-indigo-500 text-white px-5 py-2.5 rounded-xl font-bold transition disabled:opacity-50">
              {busy ? 'Making the PDF' : 'Download week PDF'}
            </button>
            <button onClick={() => window.open(`https://wa.me/?text=${encodeURIComponent(weekText(week))}`)} className="border border-gray-600 text-gray-200 px-5 py-2.5 rounded-xl font-bold hover:border-white transition">
              Share on WhatsApp
            </button>
            <button onClick={onReset} className="border border-gray-600 text-gray-200 px-5 py-2.5 rounded-xl font-bold hover:border-white transition">New plan</button>
          </div>
        </div>
        {error && <p role="alert" className="text-red-400 text-sm font-bold mt-4">{error}</p>}
        <div className="stagger grid grid-cols-2 md:grid-cols-4 xl:grid-cols-7 gap-3 mt-6">
          {week.days.map((d, i) => (
            <button key={d.day} onClick={() => setDay(i)} aria-pressed={i === day}
              className={`lift rounded-2xl border p-4 text-left min-h-[176px] flex flex-col gap-3 transition ${i === day ? 'border-indigo-500 bg-indigo-600/20' : 'border-gray-700 bg-gray-900/60 hover:border-gray-500'}`}>
              <span className="font-black text-white text-lg">{d.day}</span>
              {d.race && <span className="text-red-400 font-bold">Race</span>}
              {d.sessions.map(s => (
                <span key={s.kind} className="block">
                  <span className="block text-gray-200 font-bold">{s.kind === 'off' ? 'Off skates' : 'Skating'}, {minutesOf(s)} min</span>
                  <span aria-hidden="true" className="flex gap-0.5 h-2 mt-2">
                    {s.blocks.map(b => <span key={b.name} className="rounded-full" style={{ flex: b.duration_min, background: blockColour(b) }} />)}
                  </span>
                  <span className="block text-gray-400 text-sm mt-2 leading-snug">
                    {s.blocks.filter(b => !/^Warm|ool-down$/.test(b.name)).map(b => b.name).join(', ')}
                  </span>
                </span>
              ))}
              {!d.sessions.length && !d.race && <span className="text-gray-400">Rest</span>}
            </button>
          ))}
        </div>
      </div>
      <h2 className="text-3xl font-black text-white tracking-tight -mb-1">{today.day}</h2>
      {today.sessions.length
        ? <div className="flex flex-col gap-12">{today.sessions.map((s, i) => <SkatingSession key={`${day}-${s.kind}`} plan={s} onChange={p => change(i, p)} />)}</div>
        : <p className="text-gray-400">{today.race ? 'Race day. No training.' : 'Nothing planned. Rest is part of training.'}</p>}
    </div>
  );
}
