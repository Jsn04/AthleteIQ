// One requestAnimationFrame loop for everything on the front page that follows
// the scroll, and for the 3D. It rests while nobody needs it. It only reads
// the scroll position; scrolling itself stays the browser's.

const scrolls = new Set();
const draws = new Set();
let raf = 0;
let moved = false;

const tick = (now) => {
    raf = 0;
    if (moved) {
        moved = false;
        const y = window.scrollY;
        const vh = window.innerHeight;
        // Everybody measures first, then everybody moves, so the page is laid out once.
        const moves = [...scrolls].map((read) => read(y, vh));
        moves.forEach((move) => move?.());
    }
    draws.forEach((draw) => draw(now));
    if (draws.size) ask();
};
const ask = () => { if (!raf) raf = requestAnimationFrame(tick); };
const nudge = () => { moved = true; ask(); };

/** `read(y, vh)` runs when the page has scrolled or changed size and may return what to move. */
export function onScroll(read) {
    if (!scrolls.size) {
        window.addEventListener('scroll', nudge, { passive: true });
        window.addEventListener('resize', nudge);
    }
    scrolls.add(read);
    nudge();
    return () => {
        scrolls.delete(read);
        if (!scrolls.size) {
            window.removeEventListener('scroll', nudge);
            window.removeEventListener('resize', nudge);
        }
    };
}

/** `draw(now)` runs on every frame until the returned function is called. */
export function onDraw(draw) {
    draws.add(draw);
    ask();
    return () => draws.delete(draw);
}

export const clamp = (v) => Math.min(1, Math.max(0, v));
/** From 0 to 1 while `v` goes from `a` to `b`, slow at both ends. */
export const between = (v, a, b) => { const k = clamp((v - a) / (b - a)); return k * k * (3 - 2 * k); };
