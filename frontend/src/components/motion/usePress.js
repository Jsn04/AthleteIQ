import { useEffect } from 'react';

/**
 * Lets buttons and links give under a finger the moment it lands. Browsers show
 * their own pressed state only after the finger lifts. A mouse or a keyboard
 * needs none of this. The look is in landing.css.
 */
export default function usePress() {
    useEffect(() => {
        let held = null;
        const release = () => { held?.classList.remove('pressed'); held = null; };
        const down = (e) => {
            release();
            if (e.pointerType === 'mouse') return;
            held = e.target.closest?.('.landing :is(a, button)') || null;
            held?.classList.add('pressed');
        };
        // A finger that starts to scroll cancels the press by itself.
        const ends = ['pointerup', 'pointercancel'];
        document.addEventListener('pointerdown', down);
        ends.forEach((k) => document.addEventListener(k, release));
        return () => {
            release();
            document.removeEventListener('pointerdown', down);
            ends.forEach((k) => document.removeEventListener(k, release));
        };
    }, []);
}
