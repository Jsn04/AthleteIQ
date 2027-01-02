import React from 'react';

const ANSWERS = [['Energy', 'energy'], ['Sleep', 'sleep'], ['Soreness', 'soreness'], ['Mood', 'mood']];

/** Today's four answers in one row, each with its bar. */
export default function AnswerBars({ checkin }) {
    return (
        <dl className="grid grid-cols-2 sm:grid-cols-4 gap-x-6 gap-y-4 mt-6">
            {ANSWERS.map(([label, key]) => (
                <div key={key} className="t-label">
                    <div className="flex justify-between"><dt className="text-soft">{label}</dt><dd className="font-semibold tabular-nums">{checkin[key] != null ? `${checkin[key]}/10` : '–'}</dd></div>
                    <div className="h-2 rounded-full bg-line mt-2 overflow-hidden"><div className="bar-grow h-full rounded-full bg-soft" style={{ width: `${(checkin[key] || 0) * 10}%` }} /></div>
                </div>
            ))}
        </dl>
    );
}
