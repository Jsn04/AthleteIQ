import React, { useEffect, useState } from 'react';
import axios from 'axios';
import API_BASE_URL from '../config';
import { requireTrial } from '../utils/trialUtils';
import Close from '../components/common/Close';
import { Arrow, Go, Problem } from './landing/Form';
import { UNITS, parsed, shown } from '../components/performance/results';


const EFFORT_OPTIONS = [
    { label: 'Light', sub: 'Easy session', intensity: 'Low', rpe: 4 },
    { label: 'Medium', sub: 'Normal session', intensity: 'Medium', rpe: 6 },
    { label: 'Heavy', sub: 'Pushed hard', intensity: 'High', rpe: 8 },
];
const PICK = 'rounded-xl border t-label font-semibold';
const ON = 'border-accent bg-accent text-on';
const OFF = 'border-edge text-soft hover:border-soft hover:text-ink';


const FIELD = 'field';

function AthleteCard({ athlete, index, total, data, onChange, measure, onMeasure, onStart, wrong }) {
    const first = athlete.name.split(' ')[0];

    return (
        <div className="flex flex-col gap-6">
            <div>
                <div className="flex items-center gap-4">
                    <div className="flex-1 flex gap-1" aria-hidden="true">{Array.from({ length: total }, (_, i) => <span key={i} className={`h-1 flex-1 rounded-full ${i <= index ? 'bg-accent' : 'bg-line'}`} />)}</div>
                    <p className="text-soft t-label">Athlete {index + 1} of {total}</p>
                </div>
                <h3 className="t-sub mt-6">{athlete.name}</h3>
                {athlete.sport && <p className="text-soft t-label mt-1">{athlete.sport}{athlete.age ? `, age ${athlete.age}` : ''}</p>}
            </div>

            <div role="group" aria-label={`How hard did ${first} work today?`}>
                <p className="text-soft t-label font-semibold mb-2">How hard did {first} work today?</p>
                <div className="grid grid-cols-3 gap-2">
                    {EFFORT_OPTIONS.map(opt => {
                        const on = data.intensity === opt.intensity && !data.sat_out;
                        return (
                            <button key={opt.label} type="button" aria-pressed={on} onClick={() => onChange({ ...data, intensity: opt.intensity, rpe: opt.rpe, sat_out: false })} className={`${PICK} py-4 ${on ? ON : OFF}`}>
                                <span className="block t-body">{opt.label}</span><span className="font-normal">{opt.sub}</span>
                            </button>
                        );
                    })}
                </div>
            </div>

            {/* The main thing: these notes decide whether they are improving. */}
            <label className="block">
                <span className="block text-soft t-label font-semibold mb-2">{data.sat_out ? 'What happened?' : `How did ${first} do?`}</span>
                <textarea value={data.note} onChange={e => onChange({ ...data, note: e.target.value })} rows={2} className={`${FIELD} resize-none`}
                    placeholder={data.sat_out ? 'Sore knee, unwell, exams' : 'Held form well, slow starts, looked tired'} />
                {!data.sat_out && <span className="block text-soft t-label mt-2">Your notes show whether {first} is improving.</span>}
            </label>

            {/* Optional: something measured today. What it was is typed once for everybody. */}
            {!data.sat_out && (!measure.on ? (
                <button type="button" onClick={onStart} className="text-ink hover:text-ink t-label font-semibold text-left transition">+ Add a time, weight or distance (optional)</button>
            ) : (
                <div>
                    <div className="grid grid-cols-[minmax(0,1fr)_6rem_6rem] gap-2">
                        <input aria-label="What you measured" value={measure.metric} maxLength={40} placeholder="500 m, squat" onChange={e => onMeasure({ metric: e.target.value })} className={FIELD} />
                        <input aria-label="Result" value={data.value} maxLength={10} placeholder={measure.unit === 'sec' ? '48.2' : '40'} onChange={e => onChange({ ...data, value: e.target.value })} className={FIELD} />
                        <select aria-label="Unit" value={measure.unit} onChange={e => onMeasure({ unit: e.target.value })} className={`${FIELD} !px-2 !bg-none`}>
                            {UNITS.map(u => <option key={u.key} value={u.key}>{u.label}</option>)}
                        </select>
                    </div>
                    {wrong && <p role="alert" className="text-rest t-label font-semibold mt-2">Enter what you measured and a number, such as 48.2 or 1:05.3. Or leave the result empty.</p>}
                </div>
            ))}

            <button type="button" aria-pressed={data.sat_out} onClick={() => onChange({ ...data, sat_out: !data.sat_out, intensity: data.sat_out ? 'Medium' : null, rpe: data.sat_out ? 6 : 0 })}
                className={`${PICK} h-12 ${data.sat_out ? 'border-rest text-rest' : OFF}`}>{data.sat_out ? 'Marked as sat out or injured' : 'Sat out or injured today'}</button>
        </div>
    );
}

export default function BulkLogModal({ athletes, duration, onClose, onSuccess }) {
    const [step, setStep] = useState('setup'); // 'setup' | 'swipe' | 'review' | 'done'
    const [duration_, setDuration] = useState(duration || 90);
    const [currentIndex, setCurrentIndex] = useState(0);

    // Per-athlete data keyed by athlete id
    const [athleteData, setAthleteData] = useState(() =>
        Object.fromEntries(
            athletes.map(a => [a.id, { intensity: 'Medium', rpe: 6, note: '', sat_out: false, value: '' }])
        )
    );

    const [measure, setMeasure] = useState({ on: false, metric: '', unit: 'sec' });
    const [known, setKnown] = useState(null); // what this team measures most
    const [tried, setTried] = useState(false);
    useEffect(() => {
        axios.get(`${API_BASE_URL}/performance?academy_id=${localStorage.getItem('academyId') || ''}`)
            .then(r => setKnown(r.data?.measured?.[0] || null)).catch(() => { /* it can be typed */ });
    }, []);
    const metric = measure.metric.trim().replace(/\s+/g, ' ');
    const valueOf = (d) => (measure.on && !d.sat_out ? parsed(d.value, measure.unit) : null);
    const wrong = measure.on && currentIndex < athletes.length && (d => d && !d.sat_out && d.value.trim() && (!metric || valueOf(d) == null))(athleteData[athletes[currentIndex]?.id]);

    const [submitting, setSubmitting] = useState(false);
    const [submitError, setSubmitError] = useState('');


    const updateAthlete = (id, data) => {
        setAthleteData(prev => ({ ...prev, [id]: data }));
    };

    const currentAthlete = athletes[currentIndex];
    const currentData = athleteData[currentAthlete?.id];

    const canAdvance = currentData && (currentData.sat_out || currentData.intensity != null);

    const handleNext = () => {
        if (wrong) { setTried(true); return; }
        setTried(false);
        if (currentIndex < athletes.length - 1) {
            setCurrentIndex(i => i + 1);
        } else {
            setStep('review');
        }
    };

    const handleBack = () => {
        setTried(false);
        if (currentIndex > 0) setCurrentIndex(i => i - 1);
    };

    const handleSubmit = async () => {
        if (!requireTrial()) return;
        setSubmitting(true);
        setSubmitError('');
        const academyId = localStorage.getItem('academyId') || '';

        try {
            await axios.post(
                `${API_BASE_URL}/wellness/bulk-training-log?academy_id=${academyId}`,
                {
                    duration: parseInt(duration_),
                    logs: athletes.map(a => {
                        const d = athleteData[a.id];
                        return {
                            athlete_name: a.name.trim(),
                            intensity: d.sat_out ? 'Low' : d.intensity,
                            duration: d.sat_out ? 0 : parseInt(duration_),
                            rpe: d.sat_out ? 0 : d.rpe,
                            coach_notes: d.sat_out
                                ? `Sat out. ${d.note || ''}`.trim()
                                : d.note || '',
                            attended: !d.sat_out,
                            result: valueOf(d) != null && metric ? { metric, value: valueOf(d), unit: measure.unit } : null,
                        };
                    }),
                }
            );
            setStep('done');
            setTimeout(() => { onSuccess(); onClose(); }, 1800);
        } catch (err) {
            console.error('Bulk log error:', err);
            setSubmitError("That didn't save. Check your connection and try again.");
            setSubmitting(false);
        }
    };

    return (
        <div className="pop">
            <div className="max-w-md p-6" role="dialog" aria-modal="true" aria-label="Log today's session">
                <div className="flex justify-between items-start gap-4 mb-6">
                    <div>
                        <h2 className="t-sub">{step === 'done' ? 'All logged' : "Log today's session"}</h2>
                        <p className="text-soft t-label mt-2">
                            {step === 'setup' && 'Set session details'}
                            {step === 'swipe' && `${athletes.length} athletes, one at a time`}
                            {step === 'review' && 'Check before saving'}
                            {step === 'done' && `${athletes.length} athletes saved. AI is updating now.`}
                        </p>
                    </div>
                    {step !== 'done' && <Close onClick={onClose} />}
                </div>

                {step === 'setup' && (
                    <div className="flex flex-col gap-6">
                        <div>
                            <p className="text-soft t-label font-semibold mb-2">How long was today's session?</p>
                            <div className="grid grid-cols-4 gap-2">
                                {[45, 60, 90, 120].map(d => <button key={d} type="button" aria-pressed={duration_ === d} onClick={() => setDuration(d)} className={`${PICK} h-12 ${duration_ === d ? ON : OFF}`}>{d}m</button>)}
                            </div>
                            <label className="mt-4 flex items-center gap-4 text-soft t-label">Custom
                                <input type="number" value={duration_} onChange={e => setDuration(Number(e.target.value))} className="field !w-24" min="10" max="300" />minutes
                            </label>
                        </div>
                        <p className="text-soft t-label">You'll go through each athlete one by one: how hard they worked, and a short note on how they did. Takes about 2–3 minutes for {athletes.length} athletes.</p>
                        <button type="button" onClick={() => setStep('swipe')} className="btn w-full">Start logging<Arrow /></button>
                    </div>
                )}

                {step === 'swipe' && currentAthlete && (
                    <div className="flex flex-col gap-6">
                        <AthleteCard
                            athlete={currentAthlete}
                            index={currentIndex}
                            total={athletes.length}
                            data={currentData}
                            onChange={data => updateAthlete(currentAthlete.id, data)}
                            measure={measure}
                            onMeasure={change => setMeasure(m => ({ ...m, ...change }))}
                            onStart={() => setMeasure(m => ({ on: true, metric: m.metric || known?.metric || '', unit: m.metric ? m.unit : known?.unit || 'sec' }))}
                            wrong={tried && wrong}
                        />
                        <div className="flex gap-4">
                            {currentIndex > 0 && <button type="button" onClick={handleBack} className="btn-line">Back</button>}
                            <button type="button" onClick={handleNext} disabled={!canAdvance} className="btn flex-1">{currentIndex === athletes.length - 1 ? 'Review all' : 'Next athlete'}<Arrow /></button>
                        </div>
                    </div>
                )}

                {step === 'review' && (
                    <div className="flex flex-col gap-6">
                        <ul className="divide-y divide-line max-h-80 overflow-y-auto -mr-2 pr-2">
                            {athletes.map((a, i) => {
                                const d = athleteData[a.id];
                                return (
                                    <li key={a.id} className="flex items-center justify-between gap-4 py-4">
                                        <div className="min-w-0">
                                            <p className="t-body font-semibold truncate">{a.name}</p>
                                            <p className="text-soft t-label mt-1 truncate">
                                                <span className={d.sat_out ? 'text-rest' : 'text-ink'}>{d.sat_out ? 'Sat out' : d.intensity}</span>
                                                {valueOf(d) != null && metric && `, ${metric}: ${shown(valueOf(d), measure.unit)}`}{d.note && `, ${d.note}`}
                                            </p>
                                        </div>
                                        <button type="button" onClick={() => { setCurrentIndex(i); setStep('swipe'); }} className="text-soft hover:text-ink t-label font-semibold h-11 px-2">Edit</button>
                                    </li>
                                );
                            })}
                        </ul>
                        <Problem>{submitError}</Problem>
                        <form className="flex gap-4" onSubmit={(e) => { e.preventDefault(); if (!submitting) handleSubmit(); }}>
                            <button type="button" onClick={() => { setCurrentIndex(athletes.length - 1); setStep('swipe'); }} className="btn-line">Back</button>
                            <Go state={submitting ? 'busy' : submitError ? 'failed' : 'idle'} busy="Saving...">{`Save all ${athletes.length} athletes`}</Go>
                        </form>
                    </div>
                )}

                {step === 'done' && <svg viewBox="0 0 24 24" width="48" height="48" className="text-go" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" role="img" aria-label="Saved"><path d="m5 12.5 4.500 4.500L19 7.500" /></svg>}
            </div>
        </div>
    );
}
