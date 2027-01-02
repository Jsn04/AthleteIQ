import React, { useEffect, useState } from 'react';
import { LEVEL_FILL } from '../../components/common/risk';
import { prefersStill } from '../../components/motion/useInView';
import { DO, squadOf } from './squad';

const LINES = [[6, 7, 5, 8, 7, 9, 8], [5, 6, 7, 6, 8, 8, 9], [7, 6, 8, 7, 6, 8, 9]];
const DAYS = ['M', 'T', 'W', 'T', 'F', 'S'];
const GLIDE = 'cubic-bezier(.16,1,.3,1)';

/** A small look at what is behind each door. It comes to life while it is pointed at. */
export default function DoorPicture({ role, lively }) {
    const [n, setN] = useState(0);
    useEffect(() => {
        if (!lively || prefersStill()) return undefined;
        setN((x) => x + 1);
        const t = setInterval(() => setN((x) => x + 1), 1300);
        return () => clearInterval(t);
    }, [lively]);

    if (role === 'coach') {
        const four = squadOf(n, 4).sort((a, b) => a.ready - b.ready);
        return (
            <span className="block space-y-3.5" aria-hidden="true">
                {four.map((p, k) => (
                    <span key={k} className="grid grid-cols-[62px_minmax(0,1fr)_70px] items-center gap-3 text-sm">
                        <span key={p.athlete.name} className="fade-in text-gray-200 font-semibold">{p.athlete.name.split(' ')[0]}</span>
                        <span className="h-2 rounded-sm bg-white/[0.07] overflow-hidden"><span className="block h-full origin-left" style={{ transform: `scaleX(${p.ready / 100})`, background: LEVEL_FILL[p.plan], transition: `transform .8s ${GLIDE} ${k * 60}ms, background-color .4s` }} /></span>
                        <span className="font-semibold" style={{ color: LEVEL_FILL[p.plan] }}>{DO[p.plan]}</span>
                    </span>
                ))}
            </span>
        );
    }
    if (role === 'athlete') {
        const [ask, level] = [['How much energy do you have?', 7], ['How well did you sleep?', 8], ['How sore does your body feel?', 3], ['How is your mood today?', 9]][n % 4];
        return (
            <span className="flex flex-col h-full" aria-hidden="true">
                <span key={ask} className="fade-in text-gray-200 font-semibold">{ask}</span>
                <span className="flex-1 flex items-end gap-1.5 mt-3">{Array.from({ length: 10 }, (_, i) => <span key={i} className="flex-1 rounded-t-sm" style={{ height: `${24 + i * 8}%`, background: i < level ? '#4f46e5' : '#26304a', transition: `background-color .25s ${i * 40}ms` }} />)}</span>
            </span>
        );
    }
    const week = LINES[n % 3];
    return (
        <span className="flex flex-col h-full" aria-hidden="true">
            <span className="flex justify-between text-gray-200 font-semibold">The week<span className="text-emerald-300">Going well</span></span>
            <span className="flex-1 flex items-end gap-2 mt-3">{week.slice(0, 6).map((v, i) => <span key={i} className="flex-1 rounded-t-sm origin-bottom" style={{ height: `${v * 10}%`, background: i === 2 ? '#26304a' : '#818cf8', transition: `height .7s ${GLIDE} ${i * 50}ms` }} />)}</span>
            <span className="flex gap-2 pt-2 pb-3">{DAYS.map((d, i) => <span key={i} className={`flex-1 text-center text-sm font-semibold ${i === 2 ? 'text-gray-400' : 'text-gray-200'}`}>{d}</span>)}</span>
        </span>
    );
}
