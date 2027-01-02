import React from 'react';

/** The cross that closes a pop-up, the same on all of them. */
export default function Close({ onClick, disabled, className = '' }) {
    return (
        <button type="button" aria-label="Close" onClick={onClick} disabled={disabled} className={`h-11 w-11 -mr-2 -mt-2 shrink-0 flex items-center justify-center rounded-lg text-soft hover:text-ink ${className}`}>
            <svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><path d="M3 3l10 10M13 3 3 13" /></svg>
        </button>
    );
}
