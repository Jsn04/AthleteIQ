import React, { useState } from 'react';
import { Link } from 'react-router-dom';
import { METRICS, wordFor } from '../checkin/metrics';
import { LEVEL_FILL, levelText } from '../common/risk';
import Track, { Alert } from './Track';
import { ZONES, standing } from './standing';
import { average, byUrgency, norm, plainAdvice, today } from './squad';

const pageOf = (a) => `/athlete/${encodeURIComponent(a.name)}`;
const DO = Object.fromEntries(ZONES.map((z) => [z.key, z.label]));
const AT_FIRST = 8;

/** One answer on its scale of ten. */
function Scale({ m, value }) {
    return (
        <div>
            <p className="flex items-baseline justify-between gap-4 t-label"><span className="text-soft">{m.label}</span><span className="text-ink font-semibold">{wordFor(m, value)}</span></p>
            <div className="flex gap-1 mt-2" role="img" aria-label={`${m.label} ${value} out of 10`}>
                {Array.from({ length: 10 }, (_, i) => <span key={i} className="h-2.5 flex-1 rounded-sm" style={{ background: i < value ? 'rgb(var(--soft))' : 'rgb(var(--line))' }} />)}
            </div>
        </div>
    );
}

/** Whoever is picked on the track: how they answered and what to do. */
function Picked({ p, gone }) {
    const advice = p.look?.advice || (p.ready == null ? 'Ask how they feel before training.' : plainAdvice(p.row, p.plan));
    return (
        <div className="min-w-0" aria-live="polite">
            <div className="flex items-start justify-between gap-4">
                <div className="min-w-0">
                    <h3 className="t-sub truncate">{p.athlete.name}</h3>
                    <p className="t-label text-soft mt-1">
                        {p.ready != null && <>Ready <span className="text-ink font-semibold tabular-nums">{p.ready}</span></>}
                        {p.danger != null && <span className={p.ready != null ? 'ml-4' : ''}>Injury risk <span className={`font-semibold tabular-nums ${levelText(p.injury)}`}>{p.danger}</span></span>}
                    </p>
                </div>
                <Link to={pageOf(p.athlete)} className="btn-line shrink-0">Open profile</Link>
            </div>
            <p className="text-ink mt-4 max-w-prose">{gone ? 'Marked absent today.' : advice}</p>
            {p.row
                ? <div className="grid sm:grid-cols-2 gap-x-6 gap-y-6 mt-6">{METRICS.filter((m) => p.row[m.key] > 0).map((m) => <Scale key={m.key} m={m} value={Math.min(10, Math.round(p.row[m.key]))} />)}</div>
                : <p className="t-label text-soft mt-4">{p.ready == null ? 'No check-in today.' : 'No check-in today. The score is from earlier answers.'}</p>}
        </div>
    );
}

/** How everyone answered one question: how many gave each number, and the average. */
function Spread({ m, rows }) {
    const given = rows.map((r) => Math.round(r[m.key])).filter((n) => n >= 1 && n <= 10);
    if (!given.length) return null;
    const count = Array.from({ length: 10 }, (_, i) => given.filter((n) => n === i + 1).length);
    const most = Math.max(...count);
    const mean = average(rows, m.key);
    return (
        <div>
            <p className="flex items-baseline justify-between gap-4"><span className="font-semibold text-ink">{m.label}</span><span className="t-label text-soft">{wordFor(m, Math.max(1, Math.round(mean)))} <span className="text-ink font-semibold tabular-nums ml-1">{mean.toFixed(1)}</span></span></p>
            <div className="flex items-end gap-1 h-20 mt-4" role="img" aria-label={`${m.label}: ${count.map((c, i) => (c ? `${c} gave ${i + 1}` : '')).filter(Boolean).join(', ')}`}>
                {count.map((c, i) => (
                    <span key={i} title={`${c} gave ${i + 1}`} className="bar-rise flex-1 rounded-t-sm" style={{ height: c ? `${Math.max(12, (c / most) * 100)}%` : 3, background: c ? 'rgb(var(--soft))' : 'rgb(var(--line))', animationDelay: `${i * 35}ms` }} />
                ))}
            </div>
            <p className="flex justify-between border-t border-line pt-2 t-label text-soft"><span>{m.low}</span><span>{m.high}</span></p>
        </div>
    );
}

/** The whole team on one page: where each stands today, who needs a look and why, and how the team feels. */
export default function Overview({ athletes, checkins, insights, risks, attendance, gym }) {
    const [chosen, setChosen] = useState(null);
    const [show, setShow] = useState('Everyone');
    const [all, setAll] = useState(false);

    const people = athletes.map((a) => today(a, checkins, insights[a.name], risks[a.name]))
        .map((p) => ({ ...p, spot: standing(p.ready, p.plan) })).sort(byUrgency);
    // Until every score is in, "nobody" would be a guess.
    const reading = athletes.some((a) => !(a.name in insights));
    const look = people.filter((p) => p.look);
    const here = people.filter((p) => p.row);
    const placed = people.filter((p) => p.spot);
    const unplaced = people.filter((p) => !p.spot);
    const away = (p) => attendance[norm(p.athlete.name)] === 'absent';
    const absent = people.filter(away);
    const picked = people.find((p) => p.athlete.id === chosen) || look[0] || (reading ? null : placed[0] || people[0]);

    const views = {
        Everyone: people,
        'Needs attention': look,
        'Checked in': here,
        'Not checked in': people.filter((p) => !p.row),
        ...(absent.length ? { Absent: absent } : {}),
    };
    const shown = views[show] || people;
    const rows = all ? shown : shown.slice(0, AT_FIRST);

    return (
        <div className="space-y-12">
            <section aria-label="Today's squad" className="rounded-2xl bg-paper border border-line p-4 sm:p-6">
                <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-2 mb-4">
                    <h2 className="t-sub"><span className="tabular-nums">{here.length} of {people.length}</span> checked in</h2>
                    <p className="flex flex-wrap items-center gap-x-6 gap-y-1 t-label text-soft">
                        {reading && <span className="text-ink">Reading scores</span>}
                        <span className="flex items-center gap-2"><span className="w-5 h-3 rounded-full border border-dashed border-edge" />No check-in yet</span>
                        <span className="flex items-center gap-2"><Alert level="yellow" />Injury risk</span>
                    </p>
                </div>

                <Track people={placed} picked={picked?.athlete.id} onPick={setChosen} reading={reading} />
                {!reading && unplaced.length > 0 && (
                    <p className="t-label text-soft mt-4">No score yet: {unplaced.slice(0, 8).map((p, i) => <React.Fragment key={p.athlete.id}>{i > 0 && ', '}<Link to={pageOf(p.athlete)} className="text-ink underline decoration-gray-600 underline-offset-4 hover:decoration-gray-200">{p.athlete.name}</Link></React.Fragment>)}{unplaced.length > 8 && ` and ${unplaced.length - 8} more`}</p>
                )}

                <div className="grid lg:grid-cols-[minmax(0,1fr)_minmax(0,1.35fr)] gap-x-12 gap-y-6 mt-6">
                    {picked && <div className="lg:order-2 lg:border-l lg:border-line lg:pl-12"><Picked p={picked} gone={away(picked)} /></div>}
                    <div className="min-w-0">
                        <h3 className="flex items-baseline justify-between font-semibold text-ink mb-2">Look here first<span className="t-label font-normal text-soft">{!reading && look.length > 0 && look.length}</span></h3>
                        {!look.length && <p className="text-soft t-label py-2">{reading ? 'Reading everyone’s scores.' : 'Nobody needs a closer look today.'}</p>}
                        <ul className="-mx-4 max-h-[22.6rem] overflow-y-auto">
                            {look.map((p) => {
                                const on = picked === p;
                                return (
                                    <li key={p.athlete.id}>
                                        <button type="button" aria-pressed={on} onClick={() => setChosen(p.athlete.id)}
                                            className={`w-full flex items-center gap-4 rounded-xl px-4 py-4 text-left transition-colors ${on ? 'bg-line' : 'hover:bg-line/50'}`}>
                                            <span className="w-2.5 h-2.5 rounded-full shrink-0" style={{ background: LEVEL_FILL[p.look.level] }} />
                                            <span className="flex-1 min-w-0 truncate font-semibold text-ink">{p.athlete.name}</span>
                                            <span className="t-label text-soft shrink-0 tabular-nums">{p.look.cause.replace('Ready to train: ', 'Ready ').replace('/100', '')}</span>
                                        </button>
                                    </li>
                                );
                            })}
                        </ul>
                    </div>
                </div>
            </section>

            <section aria-labelledby="feel">
                <h2 id="feel" className="t-sub mb-6">How the {gym ? 'floor' : 'team'} feels</h2>
                {here.length > 0
                    ? <div className="grid sm:grid-cols-2 xl:grid-cols-4 gap-x-12 gap-y-12">{METRICS.map((m) => <Spread key={m.key} m={m} rows={here.map((p) => p.row)} />)}</div>
                    : <p className="text-soft">This fills in with the first check-in.</p>}
            </section>

            <section aria-labelledby="team">
                <div className="flex flex-wrap items-center justify-between gap-x-6 gap-y-4 mb-4">
                    <h2 id="team" className="t-sub">The whole team</h2>
                    <div className="flex flex-wrap gap-2" role="group" aria-label="Who to show">
                        {Object.entries(views).map(([label, who]) => (
                            <button key={label} type="button" aria-pressed={show === label} onClick={() => setShow(label)}
                                className={`px-4 py-2 rounded-full t-label font-semibold border transition-colors ${show === label ? 'bg-accent border-accent text-on' : 'border-soft/40 text-soft hover:border-soft hover:text-ink'}`}>
                                {label} <span className="tabular-nums">{who.length}</span>
                            </button>
                        ))}
                    </div>
                </div>
                {!shown.length ? <p className="text-soft py-4">Nobody here right now.</p> : (
                    <table className="w-full text-left">
                        <thead className="t-label text-soft">
                            <tr className="border-b border-line">
                                <th scope="col" className="font-normal py-2 pr-4">Athlete</th>
                                <th scope="col" className="font-normal py-2 pr-4 hidden md:table-cell w-[18%]">Check-in</th>
                                <th scope="col" className="font-normal py-2 pr-4 w-[30%] sm:w-[34%]">Ready</th>
                                <th scope="col" className="font-normal py-2 pr-4 w-16 sm:w-[11%]">Injury</th>
                                <th scope="col" className="font-normal py-2 hidden sm:table-cell w-[12%]">Today</th>
                            </tr>
                        </thead>
                        <tbody>
                            {rows.map((p) => (
                                <tr key={p.athlete.id} className="relative border-b border-line hover:bg-line/50 transition-colors">
                                    <td className="py-4 pr-4 font-semibold text-ink"><Link to={pageOf(p.athlete)} className="after:absolute after:inset-0">{p.athlete.name}</Link><span className={`block md:hidden t-label font-normal ${p.row ? 'text-go' : 'text-soft'}`}>{p.row ? 'Checked in' : 'Not yet'}</span></td>
                                    <td className={`py-4 pr-4 t-label hidden md:table-cell ${p.row ? 'text-go' : 'text-soft'}`}>{p.row ? 'Checked in' : 'Not yet'}</td>
                                    <td className="py-4 pr-4">
                                        <span className="flex items-center gap-4"><span className="w-7 font-semibold tabular-nums text-ink">{p.ready ?? '–'}</span><span className="flex-1 max-w-[260px] h-2 rounded-sm overflow-hidden" aria-hidden="true"><span className="block h-full" style={{ width: `${p.ready ?? 0}%`, background: LEVEL_FILL[p.rest] }} /></span></span>
                                    </td>
                                    <td className={`py-4 pr-4 font-semibold tabular-nums ${levelText(p.injury)}`}>{p.danger ?? '–'}</td>
                                    <td className="py-4 t-label text-soft hidden sm:table-cell">{away(p) ? 'Absent' : DO[p.plan] || 'Ask first'}</td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                )}
                {shown.length > AT_FIRST && <button type="button" onClick={() => setAll(!all)} className="mt-6 text-soft hover:text-ink t-label font-semibold underline underline-offset-4">{all ? 'Show fewer' : `Show all ${shown.length}`}</button>}
            </section>
        </div>
    );
}
