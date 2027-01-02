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
    <div>
      <div>
        <div className="flex justify-between items-start gap-6 flex-wrap">
          <div>
            <h2 className="t-sub">{week.title}</h2>
            <p className="text-soft mt-1 max-w-[40rem]">{LEVEL_NAMES[week.level]}. {week.note}</p>
          </div>
          <div className="flex gap-2 flex-wrap">
            <button type="button" onClick={pdf} disabled={busy} className="btn">
              {busy ? 'Making the PDF' : 'Download week PDF'}
            </button>
            <button type="button" onClick={() => window.open(`https://wa.me/?text=${encodeURIComponent(weekText(week))}`)} className="btn-line">
              Share on WhatsApp
            </button>
            <button type="button" onClick={onReset} className="btn-line">New plan</button>
          </div>
        </div>
        {error && <p role="alert" className="text-rest t-label font-semibold mt-4">{error}</p>}
        <div className="stagger grid grid-cols-2 md:grid-cols-4 xl:grid-cols-7 gap-2 mt-6">
          {week.days.map((d, i) => (
            <button key={d.day} onClick={() => setDay(i)} aria-pressed={i === day}
              className={`rounded-2xl border p-4 text-left min-h-[176px] flex flex-col gap-4 ${i === day ? 'border-ink' : 'border-line hover:border-soft'}`}>
              <span className="font-semibold text-ink t-body">{d.day}</span>
              {d.race && <span className="font-semibold">Race</span>}
              {d.sessions.map(s => (
                <span key={s.kind} className="block">
                  <span className="block t-label font-semibold">{s.kind === 'off' ? 'Off skates' : 'Skating'}, {minutesOf(s)} min</span>
                  <span aria-hidden="true" className="flex gap-[2px] h-2 mt-2">
                    {s.blocks.map(b => <span key={b.name} className="rounded-full" style={{ flex: b.duration_min, background: blockColour(b) }} />)}
                  </span>
                  <span className="block text-soft t-label mt-2">
                    {s.blocks.filter(b => !/^Warm|ool-down$/.test(b.name)).map(b => b.name).join(', ')}
                  </span>
                </span>
              ))}
              {!d.sessions.length && !d.race && <span className="text-soft">Rest</span>}
            </button>
          ))}
        </div>
      </div>
      <h2 className="t-sub mt-12 mb-6">{today.day}</h2>
      {today.sessions.length
        ? <div className="space-y-12">{today.sessions.map((s, i) => <SkatingSession key={`${day}-${s.kind}`} plan={s} onChange={p => change(i, p)} />)}</div>
        : <p className="text-soft">{today.race ? 'Race day. No training.' : 'Nothing planned. Rest is part of training.'}</p>}
    </div>
  );
}
