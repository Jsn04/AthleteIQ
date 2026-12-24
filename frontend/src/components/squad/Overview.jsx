import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import Figure from '../motion/Figure';
import { METRICS, wordFor } from '../checkin/metrics';
import { LEVEL_FILL, levelText, readyText } from '../common/risk';
import { average, byUrgency, norm, today } from './squad';

const ROUND = 2 * Math.PI * 52;
const Card = ({ title, note, children, className = '' }) => (
    <section className={`bg-gray-800 rounded-2xl p-5 sm:p-6 border border-gray-700 ${className}`}>
        {title && (
            <div className="flex justify-between items-baseline gap-3 mb-4">
                <h2 className="text-lg font-black text-white tracking-tight">{title}</h2>
                {note && <p className="text-gray-400 text-xs shrink-0">{note}</p>}
            </div>
        )}
        {children}
    </section>
);
const pageOf = (a) => `/athlete/${encodeURIComponent(a.name)}`;
const TAG = { red: 'bg-rose-500/10 text-rose-300 border-rose-500/30', yellow: 'bg-amber-500/10 text-amber-300 border-amber-500/30' };

/** The whole team on one page: who has checked in, who needs a look, and what today should be for each. */
export default function Overview({ athletes, checkins, insights, risks, attendance, gym }) {
    const [all, setAll] = useState(false);
    const [part, setPart] = useState('');
    const [show, setShow] = useState('Everyone');

    const people = athletes.map((a) => today(a, checkins, insights[a.name], risks[a.name])).sort(byUrgency);
    // Until every score is in, "nobody" would be a guess.
    const reading = athletes.some((a) => !(a.name in insights));
    const look = people.filter((p) => p.look);
    const here = people.filter((p) => p.row);
    const absent = people.filter((p) => attendance[norm(p.athlete.name)] === 'absent');
    const count = (level) => people.filter((p) => p.level === level).length;

    const plan = [
        ['Train as planned', here.filter((p) => p.plan === 'green'), LEVEL_FILL.green],
        ['Go easier', here.filter((p) => p.plan === 'yellow'), LEVEL_FILL.yellow],
        ['Rest', here.filter((p) => p.plan === 'red'), LEVEL_FILL.red],
        ['No check-in or score yet', people.filter((p) => !p.row || p.plan === 'unknown'), '#4b5563'],
    ];
    const views = {
        Everyone: people,
        'Needs attention': look,
        'Checked in': here,
        'Not checked in': people.filter((p) => !p.row),
        ...(absent.length ? { Absent: absent } : {}),
    };
    const shown = views[show] || people;

    return (
        <div className="space-y-5">
            <div className="grid lg:grid-cols-5 gap-5">
                <Card className="lg:col-span-2 flex flex-col justify-center">
                    <div className="flex items-center gap-6">
                        <div className="relative w-32 h-32 shrink-0">
                            <svg viewBox="0 0 120 120" className="w-full h-full -rotate-90" aria-hidden="true">
                                <circle cx="60" cy="60" r="52" fill="none" stroke="#374151" strokeWidth="9" />
                                <circle className="ring-draw" cx="60" cy="60" r="52" fill="none" stroke="#6366f1" strokeWidth="9" strokeLinecap={here.length ? 'round' : 'butt'}
                                    strokeDasharray={ROUND} strokeDashoffset={ROUND * (1 - here.length / Math.max(1, people.length))} />
                            </svg>
                            <div className="absolute inset-0 flex flex-col items-center justify-center">
                                <span className="text-4xl font-black leading-none"><Figure value={here.length} /></span>
                                <span className="text-gray-400 text-xs mt-1">of {people.length}</span>
                            </div>
                        </div>
                        <div className="min-w-0">
                            <h2 className="text-xl font-black tracking-tight">Checked in today</h2>
                            <p className="text-gray-400 text-sm mt-1 leading-relaxed">
                                {reading ? "Reading everyone's scores." : look.length ? `${look.length} to look at before you train.` : 'Nobody needs a closer look.'}
                            </p>
                        </div>
                    </div>
                    <div className="grid grid-cols-4 gap-2 mt-6">
                        {[['High risk', 'red'], ['Caution', 'yellow'], ['Low risk', 'green'], ['No score', 'unknown']].map(([label, level]) => (
                            <div key={level} className="bg-gray-900/50 rounded-xl px-1 py-3 text-center border border-gray-700/50">
                                <p className={`text-2xl font-black ${levelText(level)}`}>{reading ? '–' : <Figure value={count(level)} />}</p>
                                <p className="text-gray-400 text-[11px] mt-0.5">{label}</p>
                            </div>
                        ))}
                    </div>
                </Card>

                <Card className="lg:col-span-3" title="Look here first" note={reading ? 'Checking scores' : look.length ? `${look.length} of ${people.length}` : ''}>
                    {!look.length && (
                        <p className="text-gray-300 text-sm py-4">{reading ? "Reading everyone's scores. This takes a few seconds." : 'Nobody is at risk right now.'}</p>
                    )}
                    <ul className="divide-y divide-gray-700/60 -my-3">
                        {look.slice(0, all ? undefined : 3).map((p) => (
                            <li key={p.athlete.id}>
                                <Link to={pageOf(p.athlete)} className="flex items-start gap-4 py-3.5 group">
                                    <span className="w-11 h-11 rounded-full border-[3px] flex items-center justify-center font-black shrink-0 bg-gray-900" style={{ borderColor: LEVEL_FILL[p.look.level] }}>{p.athlete.name[0]}</span>
                                    <span className="min-w-0 flex-1">
                                        <span className="flex items-center gap-2 flex-wrap">
                                            <span className="font-black text-white group-hover:text-indigo-300 transition">{p.athlete.name}</span>
                                            <span className={`text-xs font-bold px-2.5 py-0.5 rounded-full border ${TAG[p.look.level]}`}>{p.look.cause}</span>
                                        </span>
                                        <span className="block text-gray-400 text-sm mt-1 leading-relaxed">{p.look.reason}</span>
                                        <span className="block text-gray-100 text-sm font-semibold mt-0.5 leading-relaxed">{p.look.advice}</span>
                                    </span>
                                    <span className="text-gray-500 text-lg mt-2" aria-hidden="true">›</span>
                                </Link>
                            </li>
                        ))}
                    </ul>
                    {look.length > 3 && (
                        <button type="button" onClick={() => setAll(!all)} className="mt-5 text-indigo-400 hover:text-indigo-300 text-sm font-bold">{all ? 'Show fewer' : `Show all ${look.length}`}</button>
                    )}
                </Card>
            </div>

            <div className="grid lg:grid-cols-2 gap-5">
                <Card title="Today's training" note="What each should do">
                    <div className="flex gap-0.5 h-3.5 rounded-full overflow-hidden mb-3 bg-gray-900" aria-hidden="true">
                        {!reading && plan.map(([label, who, colour]) => who.length > 0 && <div key={label} className="bar-grow" style={{ flex: who.length, background: colour }} />)}
                    </div>
                    {plan.map(([label, who, colour]) => (
                        <div key={label}>
                            <button type="button" disabled={!who.length || reading} aria-expanded={part === label} onClick={() => setPart(part === label ? '' : label)}
                                className="w-full flex items-center gap-3 py-2 text-left disabled:cursor-default group">
                                <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ background: colour }} />
                                <span className="flex-1 text-gray-200 text-sm group-enabled:group-hover:text-white">{label}</span>
                                <span className="text-xl font-black">{reading ? '–' : who.length}</span>
                                <span className={`text-gray-500 w-3 transition-transform ${part === label ? 'rotate-90' : ''} ${who.length && !reading ? '' : 'opacity-0'}`} aria-hidden="true">›</span>
                            </button>
                            {part === label && (
                                <div className="drop-in flex flex-wrap gap-2 pb-3 pl-5">
                                    {who.map((p) => <Link key={p.athlete.id} to={pageOf(p.athlete)} className="bg-gray-900/60 border border-gray-700 hover:border-gray-500 rounded-full px-3 py-1 text-xs font-bold text-gray-200 transition">{p.athlete.name}</Link>)}
                                </div>
                            )}
                        </div>
                    ))}
                </Card>

                <Card title={`How the ${gym ? 'floor' : 'team'} feels today`} note={here.length ? `Average of ${here.length} check-in${here.length === 1 ? '' : 's'}` : ''}>
                    {!here.length && <p className="text-gray-400 text-sm">This fills in with the first check-in.</p>}
                    <div className="space-y-4">
                        {here.length > 0 && METRICS.map((m) => {
                            const n = average(here.map((p) => p.row), m.key);
                            return n == null ? null : (
                                <div key={m.key} className="flex items-center gap-4">
                                    <div className="flex-1">
                                        <div className="flex justify-between text-sm mb-1.5"><span className="text-gray-400">{m.label}</span><span className="text-gray-200 font-bold">{wordFor(m, Math.max(1, Math.round(n)))}</span></div>
                                        <div className="h-2 bg-gray-900 rounded-full overflow-hidden"><div className="bar-grow h-full rounded-full" style={{ width: `${n * 10}%`, background: m.track }} /></div>
                                    </div>
                                    <span className="text-2xl font-black w-12 text-right">{n.toFixed(1)}</span>
                                </div>
                            );
                        })}
                    </div>
                </Card>
            </div>

            <Card title="The whole team" note="Most pressing first">
                <div className="flex flex-wrap gap-2 mb-4" role="group" aria-label="Who to show">
                    {Object.entries(views).map(([label, who]) => (
                        <button key={label} type="button" aria-pressed={show === label} onClick={() => setShow(label)}
                            className={`px-3.5 py-2 rounded-full text-xs font-bold border transition ${show === label ? 'bg-indigo-600 border-indigo-500 text-white' : 'bg-gray-900/60 border-gray-700 text-gray-300 hover:border-gray-500'}`}>
                            {label} <span className="opacity-70">{who.length}</span>
                        </button>
                    ))}
                </div>
                {!shown.length && <p className="text-gray-400 text-sm py-3">Nobody here right now.</p>}
                <div className="grid sm:grid-cols-2 xl:grid-cols-3 gap-2.5">
                    {shown.map((p) => (
                        <Link key={p.athlete.id} to={pageOf(p.athlete)} className="flex items-center gap-3 bg-gray-900/50 border border-gray-700/60 hover:border-gray-500 rounded-xl px-3.5 py-3 transition min-w-0">
                            <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ background: p.level === 'unknown' ? '#4b5563' : LEVEL_FILL[p.level] }} />
                            <span className="min-w-0 flex-1">
                                <span className="block text-white text-sm font-bold truncate">{p.athlete.name}</span>
                                <span className={`block text-xs ${p.row ? 'text-emerald-400' : 'text-gray-500'}`}>{p.row ? 'Checked in' : 'No check-in'}</span>
                            </span>
                            <span className="text-center w-12"><span className={`block text-lg font-black leading-tight ${readyText(p.ready)}`}>{p.ready ?? '–'}</span><span className="block text-gray-500 text-[10px]">Ready</span></span>
                            <span className="text-center w-12"><span className={`block text-lg font-black leading-tight ${levelText(p.injury)}`}>{p.danger ?? '–'}</span><span className="block text-gray-500 text-[10px]">Injury</span></span>
                        </Link>
                    ))}
                </div>
            </Card>
        </div>
    );
}
