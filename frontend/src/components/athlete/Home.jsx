import React, { useEffect, useMemo } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { aiPath, useLive } from '../../data';
import { readHistory } from '../checkin/metrics';
import AthleteShell from '../common/AthleteShell';
import Title from '../motion/Title';
import Performance from '../performance/Performance';
import { norm, today } from '../squad/squad';
import Answers from './Answers';
import Injuries from './Injuries';
import Lane from './Lane';
import { INJURY, LOAD, READY } from './lanes';

const SAYS = { green: 'train as planned', yellow: 'go easier today', red: 'rest today' };
const dayOf = (iso) => new Date(iso).toLocaleDateString('en-IN', { day: 'numeric', month: 'short' });
const real = (text) => (text && !['No data yet', 'Insight temporarily unavailable'].includes(text) ? text : '');
const H2 = 't-sub';

/** What a trainer has logged for a gym member. */
function Sessions({ logs }) {
    return (
        <section>
            <h2 className={`${H2} mb-2`}>Your sessions</h2>
            <ul>
                {logs.slice(0, 6).map((l) => (
                    <li key={l.id || l.created_at} className="grid sm:grid-cols-[88px_minmax(0,1fr)_auto] gap-x-6 gap-y-1 py-4 border-b border-line">
                        <span className="text-soft">{dayOf(l.created_at)}</span>
                        <span className="min-w-0">
                            <span className="block font-semibold">{l.workout_type || 'Session'}{l.muscle_groups?.length > 0 && <span className="font-normal text-soft">, {l.muscle_groups.join(', ')}</span>}</span>
                            {l.notes && <span className="block text-soft mt-1">“{l.notes}”</span>}
                            {l.goal_progress && <span className="block text-soft mt-1">Goal: {l.goal_progress.toLowerCase()}</span>}
                        </span>
                        <span className="text-soft sm:text-right">{[l.session_duration && `${l.session_duration} min`, l.intensity, l.progression && `${l.progression} weights`].filter(Boolean).join(', ')}</span>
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
    const injuries = hurt.data || [];
    const first = name.split(' ')[0];
    const held = me.ready != null && READY.find((z) => z.key === me.plan)?.to <= me.ready;
    const words = [real(insight?.athlete_message) || real(insight?.insight), real(insight?.athlete_advice)].filter(Boolean).join(' ');
    const load = risk?.acwr > 0 ? Number(risk.acwr) : null;
    const minutes = logs.filter((l) => Date.now() - new Date(l.created_at) < 7 * 86400000).reduce((a, l) => a + (Number(l.session_duration) || 0), 0);
    const starting = !own.length && !logs.length;

    return (
        <AthleteShell current="home" wait={past.loading} problem={past.failed && { what: 'Your dashboard', retry: past.reload }}>
            <header className="flex flex-wrap items-end justify-between gap-6 mb-6">
                <div>
                    <Title>{!starting && SAYS[me.plan] ? `${first}, ${SAYS[me.plan]}` : `Hey ${first}`}</Title>
                    <p className="text-soft mt-2">{[sport, streak > 1 ? `checked in ${streak} days in a row` : ''].filter(Boolean).join(', ')}</p>
                </div>
                {!todays && !starting && <Link to="/checkin" className="btn">Check in</Link>}
            </header>

            {starting ? (
                <section className="rounded-2xl border border-line p-6 sm:p-12">
                    <Lane parts={READY} value={null} big label="Ready to train" />
                    <p className="t-body mt-6 max-w-[36rem]">Your first check-in puts you on the track. It takes 30 seconds, and your {coach} sees it before training.</p>
                    <Link to="/checkin" className="btn mt-6">Check in</Link>
                </section>
            ) : (
                <div className="space-y-12">
                    <section aria-label="Today" className="rounded-2xl border border-line p-4 sm:p-6">
                        <Lane parts={READY} value={me.ready} part={me.plan} big tag={me.ready != null && `You ${me.ready}`} label="Ready to train" />
                        <p className="t-body mt-6 max-w-[36rem]">
                            {score.loading ? 'Working out your score.' : words || (me.ready != null ? 'Your score comes from your answers and your recent training.' : 'No score yet. It comes with your next check-in.')}
                            {held && ` Your injury risk is high, so take a step back today.`}
                        </p>
                        {!todays && me.ready != null && <p className="text-soft mt-2">This is from your earlier answers. Check in to update it.</p>}

                        <div className="grid md:grid-cols-2 gap-x-12 gap-y-6 mt-6 pt-6 border-t border-line">
                            <div>
                                <h2 className="font-semibold">Injury risk</h2>
                                <Lane parts={INJURY} value={me.danger} part={me.injury} label="Injury risk" />
                            </div>
                            {gym ? (
                                <div>
                                    <h2 className="font-semibold">Trained this week</h2>
                                    {minutes > 0 ? <p className="mt-4 t-title tabular-nums">{minutes} min</p> : <p className="text-soft mt-4">Your trainer has not logged a session yet this week.</p>}
                                </div>
                            ) : (
                                <div>
                                    <h2 className="font-semibold">Training this week</h2>
                                    {load == null && !danger.loading
                                        ? <p className="text-soft mt-4">This shows after a few weeks of logged sessions.</p>
                                        : <Lane parts={LOAD} value={load} tag={load != null && `${Math.round(load * 100)}%`} label="Training this week, next to your usual" />}
                                </div>
                            )}
                        </div>
                    </section>

                    {profile && !profile.phone && !profile.parent_phone && (
                        <p className="text-soft">Your {coach} has no number for you. <Link to="/my-profile" state={{ edit: true }} className="font-semibold text-ink hover:text-soft underline underline-offset-4">Add one</Link></p>
                    )}

                    {own.length > 0 && <Answers history={own} />}

                    <Performance plain academyId={academyId} name={name} />

                    {logs.length > 0 && gym && <Sessions logs={logs} />}

                    <Injuries list={injuries} />
                </div>
            )}
        </AthleteShell>
    );
}
