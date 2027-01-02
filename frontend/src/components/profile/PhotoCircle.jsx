import React, { useRef, useState } from 'react';
import { photoSrc, smallPhoto, words } from './profile';

/** The round photo, or initials until there is one. A click picks a new photo. */
export default function PhotoCircle({ name, photo, onPick, busy = false }) {
    const input = useRef(null);
    const [error, setError] = useState('');
    const src = photoSrc(photo);
    const initials = words(name).slice(0, 2).map((w) => w[0].toUpperCase()).join('');

    const choose = async (e) => {
        const file = e.target.files?.[0];
        e.target.value = ''; // so the same photo can be chosen again
        if (!file) return;
        setError('');
        try { onPick(await smallPhoto(file)); } catch (err) { setError(err.message); }
    };

    return (
        <div className="text-center">
            <button type="button" onClick={() => input.current.click()} disabled={busy}
                aria-label={src ? 'Change photo' : 'Add a photo'}
                className="group relative w-28 h-28 rounded-full bg-line border border-line hover:border-soft transition-colors text-ink">
                {src
                    ? <img src={src} alt="" className={`w-full h-full rounded-full object-cover ${busy ? 'opacity-50' : ''}`} />
                    : initials ? <span className="t-sub">{initials}</span> : <svg viewBox="0 0 24 24" width="40" height="40" className="mx-auto text-soft" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" aria-hidden="true"><circle cx="12" cy="8.5" r="4" /><path d="M4.5 20.5c.8-4 3.8-6 7.500-6s6.700 2 7.500 6" /></svg>}
                <span className="absolute bottom-0 right-0 w-9 h-9 rounded-full bg-accent text-on flex items-center justify-center" aria-hidden="true"><svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinejoin="round"><path d="M3 8h4l1.700-2.500h6.600L17 8h4v11H3z" /><circle cx="12" cy="13" r="3.400" /></svg></span>
            </button>
            <input ref={input} type="file" accept="image/*" onChange={choose} className="hidden" tabIndex={-1} aria-hidden="true" />
            <p className="text-soft t-label mt-2">{busy ? 'Saving your photo...' : src ? 'Change photo' : 'Add a photo'}</p>
            {error && <p className="text-rest t-label font-semibold mt-1" role="alert">{error}</p>}
        </div>
    );
}
