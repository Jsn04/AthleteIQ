import React from 'react';

export const Input = ({ label, id, ...rest }) => (
    <div>
        <label htmlFor={id} className="block text-gray-300 t-label font-semibold mb-2">{label}</label>
        <input id={id} {...rest} className="w-full rounded-xl bg-gray-950 border border-gray-700 hover:border-gray-500 focus:border-indigo-400 focus:outline-none px-4 py-4 text-white placeholder-gray-500 transition" />
    </div>
);

export const Problem = ({ children }) => (children
    ? <p role="alert" className="bg-red-500/10 border border-red-500/25 text-red-300 t-label rounded-xl px-4 py-4">{children}</p> : null);

export const Go = ({ busy, children, ...rest }) => (
    <button type="submit" disabled={busy} className="btn-indigo w-full text-white font-semibold py-4 rounded-xl flex items-center justify-center gap-2 disabled:opacity-60" {...rest}>
        {busy && <span className="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin" />}{children}
    </button>
);
