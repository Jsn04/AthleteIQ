import React, { useState } from 'react';
import api from '../../api';
import Chips from '../checkin/Chips';
import { Field } from '../profile/ProfileFields';
import { reason } from '../profile/profile';
import { UNITS, parsed } from './results';

/** One thing measured for the whole squad: pick it once, then type everybody's result in one list. */
export default function SquadResults({ academyId, team, measured, first, onClose, onSaved }) {
    const [metric, setMetric] = useState(measured[0]?.metric || '');
    const [unit, setUnit] = useState(measured[0]?.unit || 'sec');
    const [typed, setTyped] = useState({});
    const [tried, setTried] = useState(false);
    const [error, setError] = useState('');
    const [busy, setBusy] = useState(false);

    // Whoever was tapped comes first, then the alphabet.
    const people = [...team].sort((a, b) => (b.id === first) - (a.id === first) || a.name.localeCompare(b.name));
    const given = people.filter((p) => (typed[p.id] || '').trim());
    const wrong = given.filter((p) => parsed(typed[p.id], unit) == null);

    const save = async (e) => {
        e.preventDefault();
        if (busy) return;
        if (!metric.trim() || !given.length || wrong.length) {
            setTried(true);
            setError(!metric.trim() ? 'Say what was measured.' : !given.length ? 'Enter at least one result.' : `Check ${wrong.map((p) => p.name.split(' ')[0]).join(', ')}.`);
            return;
        }
        setBusy(true);
        setError('');
        try {
            await api.post('/performance/squad', {
                metric: metric.trim(), unit, results: given.map((p) => ({ athlete_name: p.name, value: parsed(typed[p.id], unit) })),
            }, { params: { academy_id: academyId }, timeout: 90000 });
            onSaved(given.length, metric.trim());
        } catch (err) {
            setError(reason(err, "Nothing was saved. Check your connection and try again."));
            setBusy(false);
        }
    };

    return (
        <div className="fixed inset-0 bg-black/80 backdrop-blur-sm z-50 flex items-center justify-center p-4" onClick={() => !busy && !given.length && onClose()}>
            <form onSubmit={save} noValidate role="dialog" aria-label="Time the squad" onClick={(e) => e.stopPropagation()}
                className="drop-in bg-gray-900 border border-gray-700 rounded-2xl w-full max-w-lg max-h-[88vh] flex flex-col">
                <div className="flex justify-between items-start p-6 pb-4">
                    <div><h2 className="text-xl font-black text-white">Time the squad</h2><p className="text-gray-400 text-sm mt-0.5">Leave anyone blank who wasn't there.</p></div>
                    <button type="button" onClick={onClose} disabled={busy} aria-label="Close" className="text-gray-400 hover:text-white text-xl">✕</button>
                </div>
                <div className="px-6 space-y-3 pb-4 border-b border-gray-800">
                    {measured.length > 0 && <Chips label="Measured before" options={measured.slice(0, 6).map((m) => m.metric)} picked={[metric]}
                        onToggle={(m) => { setMetric(m); setUnit(measured.find((x) => x.metric === m).unit); }} />}
                    <Field label="What was measured" placeholder="500 m, squat, long jump" maxLength={40} value={metric} onChange={(e) => { setMetric(e.target.value); setError(''); }} />
                    <Chips label="Unit" options={UNITS.map((u) => u.label)} picked={[UNITS.find((u) => u.key === unit)?.label]} onToggle={(l) => setUnit(UNITS.find((u) => u.label === l).key)} />
                </div>
                <ul className="overflow-y-auto flex-1 px-6 py-3 divide-y divide-gray-800">
                    {people.map((p) => {
                        const bad = tried && wrong.includes(p);
                        return (
                            <li key={p.id}>
                                <label className="flex items-center gap-4 py-2.5">
                                    <span className="flex-1 text-white font-bold text-sm truncate">{p.name}</span>
                                    <input value={typed[p.id] || ''} aria-invalid={bad} placeholder={unit === 'sec' ? '48.2 or 1:05.3' : unit}
                                        onChange={(e) => { setTyped({ ...typed, [p.id]: e.target.value }); setError(''); }}
                                        className={`w-36 bg-gray-800 border rounded-xl px-3 py-2 text-white text-sm text-right placeholder-gray-600 focus:outline-none ${bad ? 'border-rose-500' : 'border-gray-700 focus:border-indigo-500'}`} />
                                </label>
                            </li>
                        );
                    })}
                </ul>
                <div className="p-6 pt-4 border-t border-gray-800">
                    {error && <p role="alert" className="text-rose-300 text-sm font-bold mb-3">{error}</p>}
                    <button type="submit" disabled={busy} className="w-full bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 text-white py-3 rounded-xl text-sm font-black transition">
                        {busy ? 'Saving...' : given.length ? `Save ${given.length} result${given.length === 1 ? '' : 's'}` : 'Save results'}
                    </button>
                </div>
            </form>
        </div>
    );
}
