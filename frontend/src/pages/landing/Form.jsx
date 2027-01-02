import React from 'react';

export const Input = ({ label, id, ...rest }) => (
    <div>
        <label htmlFor={id} className="block text-soft t-label font-semibold mb-2">{label}</label>
        <input id={id} {...rest} className="w-full rounded-xl bg-paper border border-soft/60 hover:border-soft focus:border-ink focus:outline-none px-4 py-4 text-ink placeholder-soft transition" />
    </div>
);

export const Problem = ({ children }) => (children
    ? <p role="alert" className="border border-line text-rest t-label rounded-xl px-4 py-4">{children}</p> : null);

export const Go = ({ busy, children, ...rest }) => (
    <button type="submit" disabled={busy} className="btn-indigo w-full text-ink font-semibold py-4 rounded-xl flex items-center justify-center gap-2 disabled:opacity-60" {...rest}>
        {busy && <span className="w-4 h-4 border-2 border-ink/40 border-t-ink rounded-full animate-spin" />}{children}
    </button>
);
