import { useEffect } from 'react';
import { prefersStill } from './useInView';

const EASE = 'cubic-bezier(.2,.8,.2,1)';
const RISE = 28;        // px each section travels
const TIME = 720;       // ms
const STEP = 75;        // ms between neighbours that arrive together

const hasSurface = (el) => /(^|\s)(bg-|border(\s|$))/.test(el.getAttribute('class') || '');
const isGroup = (el) => {
    const c = el.getAttribute('class') || '';
    if (hasSurface(el)) return false;
    return /(^|\s)(grid|stagger)(\s|$)|(^|\s)space-y-/.test(c) || !!el.querySelector('.stagger');
};

/** The cards and rows that move on their own: grids and lists are opened up. */
const pieces = (el, depth = 0, out = []) => {
    for (const child of el.children) {
        if (child.matches('.fixed, script, style')) continue;
        if (depth < 4 && child.children.length > 0 && isGroup(child)) pieces(child, depth + 1, out);
        else out.push(child);
    }
    return out;
};

/**
 * Motion for every portal page, in one place. Each section of a `.page-enter`
 * column rises into place the first time it is actually on screen, so what is
 * below the fold moves when it is scrolled to and not before anyone sees it.
 * Sections that arrive later, once their data has loaded, are treated the
 * same. Nothing ever plays twice.
 *
 * State lives in a data attribute because React rewrites `class` whenever a
 * card changes colour, and that must not restart anything.
 */
export default function PageMotion() {
    useEffect(() => {
        if (prefersStill() || !window.IntersectionObserver || !Element.prototype.animate) return undefined;

        const io = new IntersectionObserver((entries) => {
            const arriving = entries
                .filter((e) => e.isIntersecting)
                .sort((a, b) => (a.boundingClientRect.top - b.boundingClientRect.top)
                    || (a.boundingClientRect.left - b.boundingClientRect.left));
            arriving.forEach(({ target: el }, i) => {
                io.unobserve(el);
                const delay = Math.min(i, 7) * STEP;
                el.animate(
                    [{ opacity: 0, transform: `translateY(${RISE}px) scale(.985)` }, { opacity: 1, transform: 'none' }],
                    { duration: TIME, delay, easing: EASE, fill: 'backwards' },
                );
                el.style.opacity = '';
                // Bars and rings inside wait for their card to show.
                setTimeout(() => { el.dataset.mv = 'in'; }, delay + 120);
            });
        }, { rootMargin: '0px 0px -7% 0px' });

        // Content must never depend on an animation. A section scrolled past too
        // quickly to be noticed, or on screen while the browser is too busy to
        // report it, is simply shown.
        const rescue = () => {
            document.querySelectorAll('[data-mv="wait"]').forEach((el) => {
                if (el.getBoundingClientRect().top > window.innerHeight * 0.9) return;
                if (el.getAnimations().length) return;
                io.unobserve(el);
                el.style.opacity = '';
                el.dataset.mv = 'in';
            });
        };
        let timer = 0;
        const rescueSoon = () => {
            clearTimeout(timer);
            timer = setTimeout(rescue, 450);
        };
        window.addEventListener('scroll', rescueSoon, { passive: true });

        const scan = () => {
            let found = false;
            document.querySelectorAll('.page-enter').forEach((page) => {
                pieces(page).forEach((el) => {
                    if (el.dataset.mv) return;
                    el.dataset.mv = 'wait';
                    el.style.opacity = '0';
                    io.observe(el);
                    found = true;
                });
            });
            if (found) rescueSoon();
        };
        scan();
        // Runs before the browser paints, so a new section never flashes.
        const mo = new MutationObserver(scan);
        mo.observe(document.getElementById('root'), { childList: true, subtree: true });

        // The soft light that follows the pointer across a `.glow` card.
        const light = (e) => {
            const card = e.target.closest && e.target.closest('.glow');
            if (!card) return;
            const r = card.getBoundingClientRect();
            card.style.setProperty('--mx', `${e.clientX - r.left}px`);
            card.style.setProperty('--my', `${e.clientY - r.top}px`);
        };
        window.addEventListener('pointermove', light, { passive: true });

        return () => {
            mo.disconnect();
            io.disconnect();
            clearTimeout(timer);
            window.removeEventListener('scroll', rescueSoon);
            window.removeEventListener('pointermove', light);
            document.querySelectorAll('[data-mv="wait"]').forEach((el) => {
                el.style.opacity = '';
                delete el.dataset.mv;
            });
        };
    }, []);
    return null;
}
