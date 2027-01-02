import React, { useEffect, useMemo } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { aiPath, useLive } from '../../data';
import { readHistory } from '../checkin/metrics';
import AthleteShell from '../common/AthleteShell';
import { LEVEL_FILL } from '../common/risk';
import Title from '../motion/Title';
import Performance from '../performance/Performance';
import { norm, today } from '../squad/squad';
import { ZONES } from '../squad/standing';
import Answers from './Answers';
import Lane from './Lane';

const READY = ZONES.map((z) => ({ ...z, color: LEVEL_FILL[z.key] }));
// The same steps as backend/alert_thresholds.py.
const INJURY = [
    { key: 'green', label: 'Low', from: 0, to: 40, share: 0.4, color: LEVEL_FILL.green },
    { key: 'yellow', label: 'Careful', from: 40, to: 70, share: 0.3, color: LEVEL_FILL.yellow },
    { key: 'red', label: 'High', from: 70, to: 100, share: 0.3, color: LEVEL_FILL.red },
];
const LOAD = [
    { key: 'less', label: 'Less', from: 0, to: 0.8, share: 0.3, color: LEVEL_FILL.yellow },
    { key: 'usual', label: 'Your usual', from: 0.8, to: 1.3, share: 0.36, color: LEVEL_FILL.green },
    { key: 'more', label: 'More', from: 1.3, to: 1.5, share: 0.17, color: LEVEL_FILL.yellow },
    { key: 'far', label: 'High', from: 1.5, to: 2.2, share: 0.17, color: LEVEL_FILL.red },
];
const SAYS = { green: 'train as planned', yellow: 'go easier today', red: 'rest today' };
const STATUS = { active: ['Active', 'text-rose-300'], recovering: ['Recovering', 'text-amber-300'] };
const dayOf = (iso) => new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
const real = (text) => (text && !['No data yet', 'Insight temporarily unavailable'].includes(text) ? text : '');
const H2 = 'text-xl font-bold tracking-tight text-white';

/** What a trainer has logged for a gym member. */
function Sessions({ logs }) {
    return (
        <section>
            <h2 className={`${H2} mb-3`}>Your sessions</h2>
            <ul>
                {logs.slice(0, 6).map((l) => (
                    <li key={l.id || l.created_at} className="grid sm:grid-cols-[88px_minmax(0,1fr)_auto] gap-x-6 gap-y-1 py-4 border-b border-gray-700/70">
                        <span className="text-gray-400">{dayOf(l.created_at)}</span>
                        <span className="min-w-0">
                            <span className="block font-semibold text-gray-100">{l.workout_type || 'Session'}{l.muscle_groups?.length > 0 && <span className="font-normal text-gray-400">, {l.muscle_groups.join(', ')}</span>}</span>
                            {l.notes && <span className="block text-gray-300 mt-1">“{l.notes}”</span>}
                            {l.goal_progress && <span className="block text-gray-400 mt-1">Goal: {l.goal_progress.toLowerCase()}</span>}
                        </span>
                        <span className="text-gray-300 sm:text-right">{[l.session_duration && `${l.session_duration} min`, l.intensity, l.progression && `${l.progression} weights`].filter(Boolean).join(', ')}</span>
                    </li>
                ))}
            </ul>
        </section>
    );
}

/** An athlete's or a gym member's own first page: what today should be, how they have felt, and whether they are getting better. */
export default function Home({ gym = false }) {
    const navigate = useNavigate();
    const name = localStorage.getItem('athleteName') || '';
    const sport = localStorage.getItem('athleteSport') || '';
    const academyId = localStorage.getItem('academyId') || '';
    const coach = gym ? 'trainer' : 'coach';

    // Each part arrives on its own, so a slow score never holds up the page.
    const mine = { academy_id: academyId };
    const who = encodeURIComponent(name);
    const past = useLive(name && `/wellness/history/${who}`, { ...mine, days: 30 }, { every: 30000 });
    const score = useLive(name && aiPath('insights', name), mine, { every: 60000, timeout: 30000 });
    const danger = useLive(name && aiPath('risks', name), mine, { every: 60000, timeout: 30000 });
    const squad = useLive('/athletes', mine);
    const hurt = useLive(name && `/injuries/${who}`, mine);

    useEffect(() => { if (!name) navigate('/login'); }, [name, navigate]);

    const rows = useMemo(() => past.data?.history || [], [past.data]);
    const own = useMemo(() => rows.filter((r) => r.logged_by !== 'trainer').slice().sort((a, b) => new Date(b.created_at) - new Date(a.created_at)), [rows]);
    const logs = rows.filter((r) => r.logged_by === 'trainer');
    const { todays, streak } = readHistory(rows);
    const insight = score.data || null;
    const risk = danger.data || null;
    const me = today({ name }, todays ? [{ ...todays, athlete_name: name }] : [], insight, risk);
    const profile = (squad.data || []).find((a) => norm(a.name) === norm(name));
    const injuries = (hurt.data || []).slice().sort((a, b) => (a.status === 'active' ? 0 : 1) - (b.status === 'active' ? 0 : 1));
    const first = name.split(' ')[0];
    const held = me.ready != null && READY.find((z) => z.key === me.plan)?.to <= me.ready;
    const words = [real(insight?.athlete_message) || real(insight?.insight), real(insight?.athlete_advice)].filter(Boolean).join(' ');
    const load = risk?.acwr > 0 ? Number(risk.acwr) : null;
    const minutes = logs.filter((l) => Date.now() - new Date(l.created_at) < 7 * 86400000).reduce((a, l) => a + (Number(l.session_duration) || 0), 0);
    const starting = !own.length && !logs.length;

    return (
        <AthleteShell current="home" wait={past.loading} problem={past.failed && { what: 'Your dashboard', retry: past.reload }}>
            <header className="flex flex-wrap items-end justify-between gap-5 mb-7">
                <div>
                    <Title className="text-3xl sm:text-5xl font-bold tracking-tight text-white">{!starting && SAYS[me.plan] ? `${first}, ${SAYS[me.plan]}` : `Hey ${first}`}</Title>
                    <p className="text-gray-400 mt-2">{[sport, streak > 1 ? `checked in ${streak} days in a row` : ''].filter(Boolean).join(', ')}</p>
                </div>
                {!todays && !starting && <Link to="/checkin" className="rounded-xl bg-indigo-600 hover:bg-indigo-500 px-7 py-3.5 font-bold text-white transition-colors">Check in</Link>}
            </header>

            {starting ? (
                <section className="rounded-2xl bg-[#141c2b] border border-gray-700/70 p-7 sm:p-10">
                    <Lane parts={READY} value={null} big label="Ready to train" />
                    <p className="text-lg text-gray-100 mt-8 max-w-prose">Your first check-in puts you on the track. It takes 30 seconds, and your {coach} sees it before training.</p>
                    <Link to="/checkin" className="inline-block mt-6 rounded-xl bg-indigo-600 hover:bg-indigo-500 px-7 py-3.5 font-bold text-white transition-colors">Check in</Link>
                </section>
            ) : (
                <div className="space-y-12">
                    <section aria-label="Today" className="rounded-2xl bg-[#141c2b] border border-gray-700/70 p-5 sm:p-8">
                        <Lane parts={READY} value={me.ready} part={me.plan} big tag={me.ready != null && `You ${me.ready}`} label="Ready to train" />
                        <p className="text-lg leading-relaxed text-gray-100 mt-6 max-w-[62ch]">
                            {score.loading ? 'Working out your score.' : words || (me.ready != null ? 'Your score comes from your answers and your recent training.' : 'No score yet. It comes with your next check-in.')}
                            {held && ` Your injury risk is high, so take a step back today.`}
                        </p>
                        {!todays && me.ready != null && <p className="text-gray-400 mt-2">This is from your earlier answers. Check in to update it.</p>}

                        <div className="grid md:grid-cols-2 gap-x-14 gap-y-9 mt-8 pt-7 border-t border-gray-700/70">
                            <div>
                                <h2 className="font-semibold text-gray-100">Injury risk</h2>
                                <Lane parts={INJURY} value={me.danger} part={me.injury} label="Injury risk" />
                            </div>
                            {gym ? (
                                <div>
                                    <h2 className="font-semibold text-gray-100">Trained this week</h2>
                                    {minutes > 0 ? <p className="mt-3 text-3xl font-bold tabular-nums text-white">{minutes} min</p> : <p className="text-gray-400 mt-3">Your trainer has not logged a session yet this week.</p>}
                                </div>
                            ) : (
                                <div>
                                    <h2 className="font-semibold text-gray-100">Training this week</h2>
                                    {load == null && !danger.loading
                                        ? <p className="text-gray-400 mt-3">This shows after a few weeks of logged sessions.</p>
                                        : <Lane parts={LOAD} value={load} tag={load != null && `${Math.round(load * 100)}%`} label="Training this week, next to your usual" />}
                                </div>
                            )}
                        </div>
                    </section>

                    {profile && !profile.phone && !profile.parent_phone && (
                        <p className="text-gray-300">Your {coach} has no number for you. <Link to="/my-profile" state={{ edit: true }} className="font-semibold text-indigo-300 hover:text-white underline underline-offset-4">Add one</Link></p>
                    )}

                    {own.length > 0 && <Answers history={own} />}

                    <Performance plain academyId={academyId} name={name} />

                    {logs.length > 0 && gym && <Sessions logs={logs} />}

                    {injuries.length > 0 && (
                        <section>
                            <h2 className={`${H2} mb-3`}>{injuries.length === 1 ? 'Injury' : 'Injuries'}</h2>
                            <ul>
                                {injuries.map((i) => {
                                    const [label, tone] = STATUS[i.status] || ['Healed', 'text-emerald-300'];
                                    return (
                                        <li key={i.id} className="flex flex-wrap items-baseline gap-x-6 gap-y-1 py-4 border-b border-gray-700/70">
                                            <span className="font-semibold text-gray-100">{i.body_part}{i.injury_type && `, ${i.injury_type.toLowerCase()}`}</span>
                                            <span className={`font-semibold ${tone}`}>{label}</span>
                                            <span className="text-gray-400">Since {dayOf(i.date_occurred)}{i.severity && `, ${i.severity}`}</span>
                                            {i.notes && <span className="text-gray-300 sm:ml-auto">{i.notes}</span>}
                                        </li>
                                    );
                                })}
                            </ul>
                        </section>
                    )}
                </div>
            )}
        </AthleteShell>
    );
}
