import React from 'react';
import { LEVEL_FILL } from '../../components/common/risk';
import { DO, SQUAD } from './squad';

const FELT = [6, 7, 5, 8, 7, 9, 8];
const DAYS = ['M', 'T', 'W', 'T', 'F', 'S'];

/** A small look at what is behind each door. */
export default function DoorPicture({ role }) {
    if (role === 'coach') {
        return (
            <span className="block space-y-3.5" aria-hidden="true">
                {[0, 1, 3, 5].map((i, k) => SQUAD[i] && (
                    <span key={i} className="grid grid-cols-[62px_minmax(0,1fr)_70px] items-center gap-3 text-sm">
                        <span className="text-gray-200 font-semibold">{SQUAD[i].athlete.name.split(' ')[0]}</span>
                        <span className="h-2 rounded-sm bg-white/[0.07]"><span className="bar-grow block h-full rounded-sm" style={{ width: `${SQUAD[i].ready}%`, background: LEVEL_FILL[SQUAD[i].plan], animationDelay: `${300 + k * 90}ms` }} /></span>
                        <span className="font-semibold" style={{ color: LEVEL_FILL[SQUAD[i].plan] }}>{DO[SQUAD[i].plan]}</span>
                    </span>
                ))}
            </span>
        );
    }
    if (role === 'athlete') {
        return (
            <span className="flex flex-col h-full" aria-hidden="true">
                <span className="text-gray-200 font-semibold">How much energy do you have?</span>
                <span className="flex-1 flex items-end gap-1.5 mt-3">
                    {Array.from({ length: 10 }, (_, i) => <span key={i} className="bar-rise flex-1 rounded-t-sm" style={{ height: `${24 + i * 8}%`, background: i < 7 ? '#4f46e5' : '#26304a', animationDelay: `${250 + i * 45}ms` }} />)}
                </span>
            </span>
        );
    }
    return (
        <span className="flex flex-col h-full" aria-hidden="true">
            <span className="flex justify-between text-gray-200 font-semibold">Meher's week<span className="text-emerald-300">Going well</span></span>
            <span className="flex-1 relative block mt-2">
                <svg viewBox="0 0 300 60" preserveAspectRatio="none" className="absolute inset-0 w-full h-full"><path d={FELT.map((n, i) => `${i ? 'L' : 'M'}${4 + i * 48.6} ${64 - n * 6}`).join(' ')} fill="none" stroke="#818cf8" strokeWidth="3" vectorEffect="non-scaling-stroke" strokeLinecap="round" strokeLinejoin="round" /></svg>
            </span>
            <span className="flex justify-between pt-2 pb-4">{DAYS.map((d, i) => <span key={i} className={`flex h-8 w-8 items-center justify-center rounded-full text-sm font-semibold ${i === 2 ? 'border border-dashed border-gray-500 text-gray-400' : 'bg-emerald-600 text-white'}`}>{d}</span>)}</span>
        </span>
    );
}
