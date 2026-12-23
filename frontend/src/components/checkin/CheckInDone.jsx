import React from 'react';
import Figure from '../motion/Figure';
import Title from '../motion/Title';
import { METRICS, wordFor, TONE } from './metrics';

const ROUND = 2 * Math.PI * 34;
const RING = { red: '#f43f5e', yellow: '#f59e0b', green: '#10b981' };

/** After sending: the new readiness score, and each answer against last time. */
export default function CheckInDone({ name, form, last, insight, tip, coach, onHome }) {
    const score = insight?.score;
    const change = (m) => {
        if (last?.[m.key] == null) return { text: 'First one', tone: 'same' };
        const d = form[m.key] - last[m.key];
        if (d === 0) return { text: 'Same', tone: 'same' };
        return { text: `${d > 0 ? '+' : '−'}${Math.abs(d)}`, tone: (m.highIsBad ? d < 0 : d > 0) ? 'good' : 'bad' };
    };
    return (
        <div className="min-h-screen bg-gray-900 text-white flex items-center justify-center p-4 sm:p-10">
            <div className="page-enter w-full max-w-md">
                <div className="text-center mb-6">
                    <span className="inline-flex w-14 h-14 rounded-full bg-emerald-500/15 border border-emerald-500/40 items-center justify-center mb-4">
                        <svg viewBox="0 0 24 24" width="26" height="26" fill="none" stroke="#34d399" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m5 12.5 4.5 4.5L19 7.5" /></svg>
                    </span>
                    <Title className="text-3xl font-black tracking-tight">{`Thanks, ${name}`}</Title>
                    <p className="text-gray-400 text-sm mt-1">Your check-in is saved and your {coach} can see it.</p>
                </div>

                <div className="bg-gray-800 rounded-2xl border border-gray-700 p-5 mb-4 flex items-center gap-5" aria-live="polite">
                    <div className="relative w-20 h-20 shrink-0">
                        <svg viewBox="0 0 80 80" className="w-full h-full -rotate-90" aria-hidden="true">
                            <circle cx="40" cy="40" r="34" fill="none" stroke="#374151" strokeWidth="6" />
                            {score != null && <circle className="ring-draw" cx="40" cy="40" r="34" fill="none" stroke={RING[insight.risk] || '#6366f1'} strokeWidth="6"
                                strokeLinecap="round" strokeDasharray={ROUND} strokeDashoffset={ROUND * (1 - score / 100)} />}
                        </svg>
                        <span className="absolute inset-0 flex items-center justify-center text-2xl font-black">{score != null ? <Figure value={score} /> : '–'}</span>
                    </div>
                    <div className="min-w-0">
                        <p className="text-white font-black">Your readiness</p>
                        <p className="text-gray-300 text-sm leading-relaxed mt-1">
                            {insight === undefined ? 'Working it out from your training and today\'s answers...'
                                : insight?.athlete_message || (score != null ? 'Out of 100, from your training and check-ins.' : 'It will be on your dashboard in a moment.')}
                        </p>
                    </div>
                </div>

                <div className="bg-gray-800 rounded-2xl border border-gray-700 p-5 mb-4">
                    <div className="flex justify-between text-xs font-bold text-gray-400 mb-3">
                        <span>Today</span><span>{last ? 'Since your last check-in' : ''}</span>
                    </div>
                    <div className="space-y-3">
                        {METRICS.map((m) => {
                            const c = change(m);
                            return (
                                <div key={m.key} className="flex items-center gap-3">
                                    <span className={`text-2xl font-black w-8 ${m.color}`}>{form[m.key]}</span>
                                    <div className="flex-1 min-w-0">
                                        <p className="text-white text-sm font-bold">{m.label}</p>
                                        <p className="text-gray-400 text-xs">{wordFor(m, form[m.key])}</p>
                                    </div>
                                    <span className={`text-sm font-black ${TONE[c.tone]}`}>{c.text}</span>
                                </div>
                            );
                        })}
                    </div>
                </div>

                <p className="bg-blue-500/10 border border-blue-500/20 rounded-2xl p-4 mb-5 text-gray-200 text-sm leading-relaxed">{tip}</p>
                <button type="button" onClick={onHome} className="w-full bg-blue-600 hover:bg-blue-500 text-white py-3.5 rounded-xl font-black transition">
                    Go to my dashboard
                </button>
            </div>
        </div>
    );
}
