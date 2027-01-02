import React from 'react';
import { Link } from 'react-router-dom';
import { useLive } from '../../data';
import { norm } from '../squad/squad';
import { Arrow } from '../../pages/landing/Form';
import DidntLoad from '../common/DidntLoad';
import Panel from '../common/Panel';
import Stats from '../common/Stats';

const GROUPS = [
    ['slipping', 'Slipping', 'Needs a look', 'rest'],
    ['improving', 'Improving', 'Biggest gains first', 'go'],
    ['steady', 'Steady', 'About the same as before', 'soft'],
];
const WORDS = { rest: 'text-rest', go: 'text-go', soft: 'text-ink' };
const TONES = { green: 'text-go', yellow: 'text-easy', red: 'text-rest', unknown: 'text-soft' };

function Line({ points, colour }) {
    if (points.length < 2) return null;
    const low = Math.min(...points);
    const gap = Math.max(...points) - low || 1;
    const at = points.map((p, i) => `${2 + (i / (points.length - 1)) * 86},${28 - ((p - low) / gap) * 24}`).join(' ');
    return <svg viewBox="0 0 90 32" className="w-24 h-9 shrink-0 hidden sm:block" aria-hidden="true"><polyline points={at} fill="none" stroke={colour} strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" /></svg>;
}

/** Whether the training is working, for the whole team. Each athlete's detail stays on their own page. */
export default function TeamPerformance({ academyId, sport }) {
    const live = useLive('/performance', { academy_id: academyId }, { timeout: 60000 });
    const data = live.failed ? null : live.data; // undefined while loading, null when it failed
    const load = live.reload;

    const team = (data?.team || []).filter((t) => !sport || norm(t.sport) === norm(sport));
    const of = (group) => team.filter((t) => t.group === group);
    const none = of('none');

    return (
        <div>
            <p className="text-soft t-body max-w-[38rem] mb-6">Is the training working? From the notes you write when you log a session, plus results and check-ins.</p>
            {data === undefined && <p className="text-soft t-body">Reading the team's notes and results.</p>}
            {data === null && <DidntLoad what="Performance" onRetry={load} />}
            {data && !team.length && <p className="text-soft t-body">Add athletes to see how they are doing.</p>}

            {team.length > 0 && (
                <>
                    <Stats three className="mb-6" items={['improving', 'steady', 'slipping'].map((key) => {
                        const [, label, , colour] = GROUPS.find(([k]) => k === key);
                        return { label, value: of(key).length, tone: of(key).length ? WORDS[colour] : '' };
                    })} />
                    {none.length === team.length && (
                        <p className="text-soft t-body border border-line rounded-2xl p-4 sm:p-6 mb-6">Write a short note about each athlete when you log a session. After a few sessions this page shows who is improving and who needs help.</p>
                    )}
                    <div className="space-y-6">
                        {GROUPS.filter(([key]) => of(key).length).map(([key, label, note, colour]) => (
                            <Panel key={key} title={<span className={WORDS[colour]}>{label}</span>} aside={<p className="text-soft t-label">{note}</p>} aria-label={label}>
                                <ul className="divide-y divide-line -my-4">
                                    {of(key).map((t) => (
                                        <li key={t.id}>
                                            <Link to={`/athlete/${encodeURIComponent(t.name)}`} className="group flex items-center gap-6 py-4">
                                                <span className="min-w-0 flex-1">
                                                    <span className="flex items-baseline gap-4 flex-wrap"><span className="t-body font-semibold group-hover:underline underline-offset-4">{t.name}</span><span className={`t-label font-semibold ${TONES[t.level]}`}>{t.title}</span></span>
                                                    <span className="block t-body mt-1">{t.headline}</span>
                                                    <span className="block text-soft t-label mt-1">{t.text}</span>
                                                </span>
                                                <Line points={t.points} colour={`rgb(var(--${colour}))`} />
                                                <Arrow className="text-soft" />
                                            </Link>
                                        </li>
                                    ))}
                                </ul>
                            </Panel>
                        ))}
                        {none.length > 0 && (
                            <Panel title="Not enough notes yet" note="Write a short note when you log their next few sessions.">
                                <ul className="flex flex-wrap gap-2">
                                    {none.map((t) => <li key={t.id}><Link to={`/athlete/${encodeURIComponent(t.name)}`} className="btn-line">{t.name}</Link></li>)}
                                </ul>
                            </Panel>
                        )}
                    </div>
                </>
            )}
        </div>
    );
}
