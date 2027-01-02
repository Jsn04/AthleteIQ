import { between, onScroll } from '../../components/motion/frame';

/** How light the page behind the fan is now, 0 to 1. The glass shows it at its edges. */
export const sky = { light: 0 };

/**
 * Leaving the first screen, worked out from where the page is scrolled to, so
 * it runs backward as well. Three speeds: the heartbeat behind moves slowest,
 * the words scroll as always, the glass fan in front moves most.
 *
 * The light comes up mostly while no words are on the background: a little
 * until the sentence has gone under the menu, and nearly all of it before the
 * next words come in at the bottom. So no text ever stands on middle grey.
 */
export default function leaving(root) {
    const pick = (q) => root.querySelector(q);
    const [first, sentence, next, light, beat, fan, prompt] = ['.first-screen', '.first-screen > p', '.day', '.sky-light', '.sky-beat', '.hero-move', '.scroll-down'].map(pick);
    sky.light = 0;
    return onScroll((y, vh) => {
        const hold = fan.parentElement;
        const gone = sentence.getBoundingClientRect().bottom + y - 72;
        const comes = next.getBoundingClientRect().top + y - vh;
        const box = hold.getBoundingClientRect();
        const wide = root.clientWidth;
        const end = first.getBoundingClientRect().bottom;
        if (end < -vh && light.dataset.done) return null;
        return () => {
            const t = 0.16 * between(y, gone * 0.35, gone) + 0.72 * between(y, gone, comes) + 0.12 * between(y, comes, comes + vh * 0.12);
            const k = between(y, vh * 0.12, comes * 0.95);
            prompt.style.opacity = (1 - between(y, 20, vh * 0.2)).toFixed(3);
            prompt.style.visibility = y > vh * 0.2 ? 'hidden' : '';
            sky.light = t;
            light.style.opacity = t.toFixed(3);
            root.classList.toggle('is-day', t > 0.5);
            light.dataset.done = end < -vh ? '1' : '';
            beat.style.transform = `translate3d(0, ${(-y * 0.3).toFixed(1)}px, 0)`;
            const aside = (wide / 2 - (box.left + box.width / 2)) * k;
            const ahead = -Math.max(0, y - comes) * 0.35;
            fan.style.transform = `translate3d(${aside.toFixed(1)}px, ${ahead.toFixed(1)}px, 0) scale(${(1 + (wide < 1024 ? 0 : 0.14) * k).toFixed(4)})`;
        };
    });
}
