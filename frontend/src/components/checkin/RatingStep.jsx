import React from 'react';
import { wordFor, compare, usual, TONE } from './metrics';

const SCALE = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

/**
 * One rating on a screen of its own: ten bars that rise like a signal, and
 * fill up to the one that is tapped. Nothing is chosen to begin with, because
 * an answer that is already there gets sent by anyone in a hurry. How it
 * compares with their usual only shows afterwards, so it can't steer them.
 */
export default function RatingStep({ metric, value, before, onRate, titleRef, children }) {
    const rated = value != null;
    const versus = rated ? compare(metric, value, usual(before, metric.key)) : null;
    return (
        <>
            <h1 ref={titleRef} tabIndex={-1} style={{ textWrap: 'balance' }} className="t-title outline-none min-h-[1.9em] sm:min-h-0">{metric.ask}</h1>

            <div className="h-16 mt-6 flex items-center gap-4" aria-live="polite">
                {rated ? (
                    <>
                        <p key={value} className="pop-in t-title tabular-nums">{value}</p>
                        <p className="t-body leading-tight">
                            <span className="block font-semibold">{wordFor(metric, value)}</span>
                            {versus && <span className={`block t-label ${TONE[versus.tone]}`}>{versus.text}</span>}
                        </p>
                    </>
                ) : <p className="text-soft t-body">Tap a bar from 1 to 10</p>}
            </div>

            <fieldset className="mt-4">
                <legend className="sr-only">{metric.ask}</legend>
                <div className="flex gap-1 sm:gap-2 h-48">
                    {SCALE.map((n) => {
                        const on = rated && n <= value;
                        return (
                            <label key={n} className="group relative flex-1 min-w-0 h-full flex flex-col justify-end items-center cursor-pointer">
                                <input type="radio" name={metric.key} value={n} checked={value === n} onChange={() => onRate(metric.key, n)}
                                    aria-label={`${n}, ${wordFor(metric, n)}`} className="peer sr-only" />
                                <span className={`bar-rise w-full rounded-lg peer-focus-visible:ring-2 peer-focus-visible:ring-ink peer-focus-visible:ring-offset-2 peer-focus-visible:ring-offset-paper ${on ? 'bg-accent' : 'bg-line group-hover:bg-edge'}`}
                                    style={{
                                        height: `${14 + n * 7}%`,
                                        transition: 'background-color var(--quick) var(--curve)',
                                        transitionDelay: on ? `${n * 22}ms` : '0ms',
                                        animationDelay: `${120 + n * 35}ms`,
                                    }} />
                                <span className={`t-label mt-2 ${value === n ? 'font-semibold text-ink' : 'text-soft'}`}>{n}</span>
                            </label>
                        );
                    })}
                </div>
                <div className="flex justify-between t-label text-soft mt-1" aria-hidden="true">
                    <span>{metric.low}</span><span>{metric.high}</span>
                </div>
            </fieldset>
            {children}
        </>
    );
}
