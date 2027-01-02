import React from 'react';

/** One part of a page: its name, something beside the name, and what is in it. */
export default function Panel({ title, aside, note, className = '', children, ...rest }) {
    return (
        <section className={`border border-line rounded-2xl p-4 sm:p-6 ${className}`} {...rest}>
            {title && (
                <header className="flex flex-wrap items-center justify-between gap-x-6 gap-y-4 mb-6">
                    <div><h2 className="t-sub">{title}</h2>{note && <p className="text-soft t-label mt-1">{note}</p>}</div>
                    {aside}
                </header>
            )}
            {children}
        </section>
    );
}
