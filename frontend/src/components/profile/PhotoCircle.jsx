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
                className="group relative w-28 h-28 rounded-full bg-indigo-500/20 border border-indigo-500/30 hover:border-indigo-400 transition focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-indigo-300">
                {src
                    ? <img src={src} alt="" className={`w-full h-full rounded-full object-cover ${busy ? 'opacity-50' : ''}`} />
                    : <span className="text-indigo-400 font-black text-3xl">{initials || '👤'}</span>}
                <span className="absolute bottom-0 right-0 w-9 h-9 rounded-full bg-indigo-600 group-hover:bg-indigo-500 border-4 border-gray-800 flex items-center justify-center text-sm transition" aria-hidden="true">📷</span>
            </button>
            <input ref={input} type="file" accept="image/*" onChange={choose} className="hidden" tabIndex={-1} aria-hidden="true" />
            <p className="text-gray-400 text-xs mt-2">{busy ? 'Saving your photo...' : src ? 'Change photo' : 'Add a photo'}</p>
            {error && <p className="text-rose-400 text-xs font-bold mt-1" role="alert">{error}</p>}
        </div>
    );
}
