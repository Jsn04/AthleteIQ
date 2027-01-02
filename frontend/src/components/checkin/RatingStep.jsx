import React from 'react';
import { wordFor, compare, usual, TONE } from './metrics';

const SCALE = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

/**
 * One rating on a screen of its own: ten bars that rise like a signal, and
 * fill up to the one that is tapped. Nothing is chosen to begin with, because
 * an answer that is already there gets sent by anyone in a hurry. How it
 * compares with their usual only shows afterwards, so it can't steer them.
 */
export default function RatingStep({ metric, value, before, onRate, titleRef, children, as: Heading = 'h1' }) {
    const rated = value != null;
    const versus = rated ? compare(metric, value, usual(before, metric.key)) : null;
    return (
        <>
            <div className="text-center">
                <span className="inline-flex w-14 h-14 rounded-2xl items-center justify-center" style={{ background: `${metric.track}1f` }}>
                    <svg viewBox="0 0 24 24" width="26" height="26" aria-hidden="true" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"
                        fill={metric.line ? 'none' : metric.track} stroke={metric.track}><path d={metric.icon} /></svg>
                </span>
                <Heading ref={titleRef} tabIndex={-1} style={{ textWrap: 'balance' }} className="text-2xl sm:text-3xl font-black tracking-tight leading-tight mt-4 outline-none">{metric.ask}</Heading>
            </div>

            <div className="h-24 mt-5 flex flex-col items-center justify-center text-center" aria-live="polite">
                {rated ? (
                    <>
                        <p key={value} className={`pop-in text-5xl font-black leading-none ${metric.color}`}>{value}</p>
                        <p className="text-white font-bold mt-2">
                            {wordFor(metric, value)}
                            {versus && <span className={`font-bold text-sm ${TONE[versus.tone]}`}> · {versus.text}</span>}
                        </p>
                    </>
                ) : <p className="text-gray-400 text-sm">Tap a bar from 1 to 10</p>}
            </div>

            <fieldset className="mt-3">
                <legend className="sr-only">{metric.ask}</legend>
                <div className="flex gap-1 sm:gap-2 h-44">
                    {SCALE.map((n) => {
                        const on = rated && n <= value;
                        return (
                            <label key={n} className="group relative flex-1 min-w-0 h-full flex flex-col justify-end items-center cursor-pointer">
                                <input type="radio" name={metric.key} value={n} checked={value === n} onChange={() => onRate(metric.key, n)}
                                    aria-label={`${n}, ${wordFor(metric, n)}`} className="peer sr-only" />
                                <span className="bar-rise w-full rounded-lg peer-focus-visible:ring-2 peer-focus-visible:ring-indigo-200 group-hover:brightness-125"
                                    style={{
                                        height: `${14 + n * 7}%`,
                                        background: on ? metric.track : '#374151',
                                        opacity: on ? 0.45 + 0.55 * (n / value) : 1,
                                        transition: 'background-color .28s ease, opacity .28s ease, filter .2s',
                                        transitionDelay: on ? `${n * 22}ms` : '0ms',
                                        animationDelay: `${120 + n * 35}ms`,
                                    }} />
                                <span className={`text-xs font-bold mt-2 ${value === n ? 'text-white' : 'text-gray-400'}`}>{n}</span>
                            </label>
                        );
                    })}
                </div>
                <div className="flex justify-between text-xs font-bold text-gray-400 mt-2" aria-hidden="true">
                    <span>{metric.low}</span><span>{metric.high}</span>
                </div>
            </fieldset>
            {children}
        </>
    );
}
