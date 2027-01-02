import React, { useState } from 'react';
import { METRICS } from '../../components/checkin/metrics';
import RatingStep from '../../components/checkin/RatingStep';

/** The real check-in, in a phone. The answers go to the next part of the page and nowhere else. */
export default function CheckInPhone({ onDone, onNext }) {
    const [step, setStep] = useState(0);
    const [given, setGiven] = useState({});
    const done = step === METRICS.length;
    const rate = (key, n) => {
        const next = { ...given, [key]: n };
        setGiven(next);
        setTimeout(() => setStep((s) => {
            if (METRICS[s]?.key !== key) return s;
            if (s + 1 === METRICS.length) onDone(next);
            return s + 1;
        }), 800);
    };
    return (
        <div className="w-full max-w-[330px] mx-auto rounded-[44px] border-[9px] border-[#05070d] bg-gray-900 outline outline-1 outline-white/20 px-5 pt-4 pb-6">
            <div className="mx-auto h-5 w-24 rounded-full bg-[#05070d] mb-4" aria-hidden="true" />
            <div className="flex gap-1.5 mb-4" aria-hidden="true">{METRICS.map((m, i) => <span key={m.key} className="h-1 flex-1 rounded-full bg-gray-700 overflow-hidden"><span className="block h-full bg-indigo-400 origin-left" style={{ transform: `scaleX(${i < step ? 1 : 0})`, transition: 'transform .5s cubic-bezier(.16,1,.3,1)' }} /></span>)}</div>
            <div className="min-h-[436px] flex flex-col justify-center">
                {done ? (
                    <div className="drop-in text-center px-1">
                        <p className="text-2xl font-bold text-white">Sent to your coach</p>
                        <p className="text-gray-300 mt-2 leading-relaxed">Not really. It stays on this page.</p>
                        <button type="button" onClick={onNext} className="btn-indigo w-full mt-7 rounded-xl px-5 py-3.5 font-bold text-white">See what your coach sees</button>
                        <button type="button" onClick={() => { setStep(0); setGiven({}); }} className="mt-4 text-gray-400 hover:text-white font-semibold">Answer again</button>
                    </div>
                ) : <div key={step} className="step-next"><RatingStep as="h3" metric={METRICS[step]} value={given[METRICS[step].key]} before={[]} onRate={rate} /></div>}
            </div>
        </div>
    );
}
