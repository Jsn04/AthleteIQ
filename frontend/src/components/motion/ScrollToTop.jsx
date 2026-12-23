import { useLayoutEffect } from 'react';
import { useNavigationType } from 'react-router-dom';

/**
 * Opens each new page at its top. Without this, tapping an athlete far down a
 * list opens the profile halfway down. Back and forward keep the browser's
 * own remembered position. `pathname` is the page being shown.
 */
export default function ScrollToTop({ pathname }) {
    const type = useNavigationType();
    useLayoutEffect(() => {
        if (type !== 'POP') window.scrollTo(0, 0);
    }, [pathname, type]);
    return null;
}
