// Where each athlete stands on the dashboard's track.

/** The three parts of the track. `from` and `to` are readiness; `share` is how much of the width it gets. */
export const ZONES = [
    { key: 'red', label: 'Rest', from: 0, to: 45, share: 0.24 },
    { key: 'yellow', label: 'Go easier', from: 45, to: 60, share: 0.3 },
    { key: 'green', label: 'Train', from: 60, to: 100, share: 0.46 },
];

/**
 * The zone an athlete stands in, and how far along it (0 to 1). That is what
 * they should do today, so a high injury risk holds them back at the end of an
 * easier zone than their score alone would give.
 */
export function standing(ready, plan) {
    const zone = ZONES.find((z) => z.key === plan);
    if (!zone || ready == null) return null;
    const at = (Number(ready) - zone.from) / (zone.to - zone.from);
    return { zone: zone.key, at: Math.min(1, Math.max(0, at)), held: Number(ready) >= zone.to && zone.key !== 'green' };
}

/** First names, with an initial where two share one. */
export function shortNames(names) {
    const first = (n) => n.trim().split(/\s+/)[0];
    const count = {};
    names.forEach((n) => { const k = first(n).toLowerCase(); count[k] = (count[k] || 0) + 1; });
    return Object.fromEntries(names.map((n) => {
        const parts = n.trim().split(/\s+/);
        return [n, count[first(n).toLowerCase()] > 1 && parts.length > 1 ? `${parts[0]} ${parts[parts.length - 1][0]}` : parts[0]];
    }));
}

/**
 * Puts name tags on the track without one covering another. Each goes as near
 * to its score as it can: a little to the side, or up a row, whichever is
 * less. It never leaves its zone. `tags` are { id, zone, at, w }.
 * Gives { spots: { id: { x, row } }, rows }.
 */
export function pack(tags, width, { gap = 8, pad = 12, up = 46 } = {}) {
    let start = 0;
    const edges = {};
    ZONES.forEach((z) => { edges[z.key] = [start * width + pad, (start + z.share) * width - pad]; start += z.share; });
    const rows = [];
    const spots = {};
    tags.map((t) => {
        const [a, b] = edges[t.zone];
        const end = Math.max(a, b - t.w);
        return { ...t, a, end, x: a + t.at * (end - a) };
    }).sort((p, q) => p.x - q.x).forEach((t) => {
        const places = [...rows, []].flatMap((taken, row) => [t.x, ...taken.flatMap(([a, b]) => [b + gap, a - gap - t.w])]
            .filter((x) => x >= t.a && x <= t.end && taken.every(([a, b]) => x >= b + gap - 0.01 || x + t.w + gap - 0.01 <= a))
            .map((x) => ({ x, row, cost: Math.abs(x - t.x) + row * up })));
        const best = places.reduce((a, b) => (b.cost < a.cost ? b : a));
        if (!rows[best.row]) rows[best.row] = [];
        rows[best.row].push([best.x, best.x + t.w]);
        spots[t.id] = { x: best.x, row: best.row };
    });
    return { spots, rows: rows.length };
}
