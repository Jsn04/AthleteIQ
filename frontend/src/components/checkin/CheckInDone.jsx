import React from 'react';
import { readyText } from '../common/risk';
import Figure from '../motion/Figure';
import Title from '../motion/Title';
import { METRICS, wordFor, TONE } from './metrics';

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
        <div className="px-5 py-6 md:px-12 lg:min-h-screen lg:flex lg:items-center">
            <div className="page-enter w-full max-w-5xl mx-auto grid lg:grid-cols-2 gap-x-24 gap-y-12 items-center">
                <div>
                    <Title>{`Thanks, ${name}`}</Title>
                    <p className="text-soft mt-2">Your check-in is saved and your {coach} can see it.</p>
                    <div className="mt-12" aria-live="polite">
                        <p className="font-semibold">Ready to train</p>
                        <p className={`t-figure tabular-nums mt-2 ${insight === undefined ? 'waiting text-edge' : score != null ? readyText(score) : 'text-edge'}`}>{score != null ? <Figure value={score} /> : '–'}</p>
                        <p className="text-soft mt-4 max-w-[26rem]">
                            {insight === undefined ? 'Working it out from your training and today\'s answers...'
                                : insight?.athlete_message || (score != null ? 'Out of 100, from your training and check-ins.' : 'It will be on your dashboard in a moment.')}
                        </p>
                    </div>
                </div>

                <div>
                    <div className="flex justify-between t-label text-soft pb-2 border-b border-line">
                        <span>Today</span><span>{last ? 'Since your last check-in' : ''}</span>
                    </div>
                    <ul>
                        {METRICS.map((m) => {
                            const c = change(m);
                            return (
                                <li key={m.key} className="flex items-center gap-4 py-4 border-b border-line">
                                    <span className="t-sub tabular-nums w-8">{form[m.key]}</span>
                                    <span className="flex-1 min-w-0">
                                        <span className="block font-semibold leading-tight">{m.label}</span>
                                        <span className="block text-soft t-label">{wordFor(m, form[m.key])}</span>
                                    </span>
                                    <span className={`font-semibold tabular-nums ${TONE[c.tone]}`}>{c.text}</span>
                                </li>
                            );
                        })}
                    </ul>
                    <p className="mt-6 max-w-[36rem]">{tip}</p>
                    <button type="button" onClick={onHome} className="btn w-full mt-6">Go to my dashboard</button>
                </div>
            </div>
        </div>
    );
}
