import { useLayoutEffect, useRef, useState } from 'react';
import { flushSync } from 'react-dom';
import { useLocation, useNavigationType } from 'react-router-dom';
import { prefersStill } from './useInView';

const HOMES = ['/', '/login', '/dashboard', '/gym-dashboard', '/athlete-dashboard', '/gym-member-dashboard', '/parent'];
const depth = (path) => (path === '/' ? 0 : path === '/login' ? 1 : HOMES.includes(path) ? 2 : path.startsWith('/athlete/') ? 4 : 3);

/**
 * The location to draw. It follows the real one through the browser's own
 * page transition: the old page slips away while the new one slides in, from
 * the right going deeper and from the left coming back. Browsers without
 * view transitions, and people who asked for less motion, just switch.
 */
export default function usePageSwitch() {
    const location = useLocation();
    const type = useNavigationType();
    const [shown, setShown] = useState(location);
    const latest = useRef(location);
    latest.current = location;
    const shownNow = useRef(shown);
    shownNow.current = shown;

    useLayoutEffect(() => {
        if (location === shown) return;
        if (location.pathname === shown.pathname || !document.startViewTransition || document.hidden || prefersStill()) {
            setShown(location);
            return;
        }
        const back = type === 'POP' || depth(location.pathname) < depth(shown.pathname);
        const root = document.documentElement;
        root.dataset.go = back ? 'back' : 'on';
        // A redirect can overtake this switch, so it always lands on the
        // newest location and never on the one that was current when it began.
        const move = document.startViewTransition(() => {
            flushSync(() => setShown(latest.current));
        });
        move.ready.catch(() => { });    // skipped by a newer switch: expected
        move.finished.catch(() => { });
        move.updateCallbackDone.catch(() => { });
        // A busy or covered window can keep the browser from starting the
        // transition at all. The page must change anyway.
        const late = setTimeout(() => {
            if (shownNow.current === latest.current) return;
            move.skipTransition();
            setShown(latest.current);
        }, 450);
        move.updateCallbackDone.finally(() => clearTimeout(late)).catch(() => { });
        // Only a new location starts a switch; `shown` changing ends one.
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [location]);

    return shown;
}
