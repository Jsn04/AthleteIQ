// How an athlete's results have moved. The server works out the change
// (backend/routes/performance.py); this only puts it into words, the same
// ones the app uses (app/lib/features/performance/data/performance.dart).

export const RATING = 'Coach rating';
export const UNITS = [
    { key: 'sec', label: 'Time' },
    { key: 'm', label: 'Metres' },
    { key: 'cm', label: 'cm' },
    { key: 'kg', label: 'kg' },
    { key: 'reps', label: 'Reps' },
    { key: 'points', label: 'Points' },
];

const trim = (n, places) => String(Number(n.toFixed(places)));

/** A result as a person would say it: 47.9 sec, 1:05.3, 40 kg, 4.7 out of 5. */
export function shown(value, unit) {
    if (unit === '/5') return `${trim(value, 1)} out of 5`;
    if (unit === 'sec' && value >= 60) {
        const minutes = Math.floor(value / 60);
        const left = Number((value - minutes * 60).toFixed(2));
        return `${minutes}:${left < 10 ? '0' : ''}${left}`;
    }
    return `${trim(value, 2)} ${unit}`.trim();
}

/** What was typed, as a number. Times can be 1:05.3. Null when it isn't one. */
export function parsed(text, unit) {
    const t = String(text || '').trim().replace(',', '.');
    const clock = unit === 'sec' && t.match(/^(\d{1,3}):([0-5]?\d(?:\.\d+)?)$/);
    const n = clock ? Number(clock[1]) * 60 + Number(clock[2]) : /^\d+(\.\d+)?$/.test(t) ? Number(t) : NaN;
    return n > 0 && n < 100000 ? n : null;
}

/** The headline for one result. */
export function headline(r) {
    if (r.direction === 'new') return 'First result';
    if (r.direction === 'same') return 'Holding steady';
    const up = r.direction === 'better';
    if (r.unit === '/5') return up ? 'Training better' : 'Training below best';
    if (r.unit === 'sec') return `${trim(r.percent, 1)}% ${up ? 'faster' : 'slower'}`;
    return `${trim(r.percent, 1)}% ${up ? 'better' : 'lower'}`;
}

export const from = (r) => (r.direction === 'new'
    ? 'The next one shows the change.'
    : `From ${shown(r.then, r.unit)} to ${shown(r.now, r.unit)}`);

export const COLOURS = { better: 'rgb(var(--go))', worse: 'rgb(var(--rest))', same: 'rgb(var(--ink))', new: 'rgb(var(--ink))' };
