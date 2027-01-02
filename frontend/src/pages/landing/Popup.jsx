import React, { useEffect, useRef } from 'react';

/** A small window over a public page. Escape, the cross or a click outside closes it. */
export default function Popup({ title, note, onClose, children }) {
    const box = useRef(null);
    const shut = useRef(onClose);
    shut.current = onClose;
    useEffect(() => {
        const before = document.activeElement;
        const key = (e) => {
            if (e.key === 'Escape') shut.current();
            if (e.key !== 'Tab' || !box.current) return;
            // Tab stays inside the window.
            const all = [...box.current.querySelectorAll('button, input, a[href]')].filter((x) => !x.disabled);
            const end = e.shiftKey ? all[0] : all[all.length - 1];
            if (document.activeElement === end || !box.current.contains(document.activeElement)) {
                e.preventDefault();
                (e.shiftKey ? all[all.length - 1] : all[0])?.focus();
            }
        };
        document.addEventListener('keydown', key);
        document.body.style.overflow = 'hidden';
        if (!box.current?.contains(document.activeElement)) box.current?.querySelector('input')?.focus();
        return () => {
            document.removeEventListener('keydown', key);
            document.body.style.overflow = '';
            before?.focus?.();
        };
    }, []);
    return (
        <div className="fixed inset-0 z-50 bg-black/75 backdrop-blur-sm overflow-y-auto p-4 flex" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
            <div ref={box} role="dialog" aria-modal="true" aria-label={title} className="m-auto w-full max-w-md rounded-3xl border border-white/10 bg-gray-900 p-6 sm:p-8 shadow-2xl">
                <div className="flex items-start justify-between gap-4 mb-6">
                    <div>
                        <h2 className="display text-4xl tracking-wide text-white leading-none">{title}</h2>
                        {note && <p className="text-gray-400 text-sm mt-2">{note}</p>}
                    </div>
                    <button type="button" onClick={onClose} aria-label="Close" className="w-10 h-10 -mr-2 -mt-1 shrink-0 rounded-xl text-gray-400 hover:text-white hover:bg-white/5 text-lg transition">✕</button>
                </div>
                {children}
            </div>
        </div>
    );
}

export const Input = ({ label, id, ...rest }) => (
    <div>
        <label htmlFor={id} className="block text-gray-300 text-sm font-semibold mb-2">{label}</label>
        <input id={id} {...rest} className="w-full rounded-xl bg-gray-950 border border-gray-700 hover:border-gray-500 focus:border-indigo-400 focus:outline-none px-4 py-3.5 text-white placeholder-gray-500 transition" />
    </div>
);

export const Problem = ({ children }) => (children
    ? <p role="alert" className="bg-red-500/10 border border-red-500/25 text-red-300 text-sm rounded-xl px-4 py-3">{children}</p> : null);

export const Go = ({ busy, children, ...rest }) => (
    <button type="submit" disabled={busy} className="btn-indigo w-full text-white font-bold py-4 rounded-xl flex items-center justify-center gap-2 disabled:opacity-60" {...rest}>
        {busy && <span className="w-4 h-4 border-2 border-white/30 border-t-white rounded-full animate-spin" />}{children}
    </button>
);
