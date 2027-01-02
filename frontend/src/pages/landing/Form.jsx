import React from 'react';

export const Input = ({ label, id, ...rest }) => (
    <div>
        <label htmlFor={id} className="block text-soft t-label font-semibold mb-2">{label}</label>
        <input id={id} {...rest} className="w-full rounded-xl bg-paper border border-soft/60 hover:border-soft focus:border-ink px-4 py-4 text-ink placeholder-soft transition" />
    </div>
);

export const Problem = ({ children }) => (children
    ? <p role="alert" className="border border-line text-rest t-label rounded-xl px-4 py-4">{children}</p> : null);

/** The arrow on a button that takes you somewhere. It moves 2 px under the mouse. */
export const Arrow = ({ className = '' }) => (
    <svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" className={`arrow shrink-0 ${className}`} aria-hidden="true"><path d="M3 8h10M9 4l4 4-4 4" /></svg>
);

const SIGN = { done: 'M3 8.5l3.5 3.5L13 5', failed: 'M4 4l8 8M12 4l-8 8' };

/** Shows that it worked, for long enough to be seen. */
export const success = (setGo) => { setGo('done'); return new Promise((r) => setTimeout(r, 450)); };

/**
 * The button that sends a form. `state` is idle, busy, done or failed, and the
 * button itself says which. After a failure it can be pressed again.
 */
export const Go = ({ state = 'idle', busy, done, off = false, children }) => (
    <button type="submit" disabled={off} data-state={state} aria-disabled={state === 'busy' || state === 'done'} className={`btn-indigo w-full text-ink font-semibold py-4 rounded-xl flex items-center justify-center gap-2 ${state === 'failed' ? 'btn-failed' : ''} disabled:opacity-50`}>
        {state === 'busy' && <span className="w-4 h-4 border-2 border-current border-t-transparent opacity-80 rounded-full animate-spin" aria-hidden="true" />}
        {SIGN[state] && <svg viewBox="0 0 16 16" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d={SIGN[state]} /></svg>}
        <span aria-live="polite">{{ idle: children, busy, done, failed: 'Try again' }[state]}</span>
    </button>
);
