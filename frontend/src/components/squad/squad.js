// Who needs a look today, and why. The app's Home follows the same rules
// (app/lib/features/squad/application/attention.dart and
// athlete/data/plain_words.dart), so change them together.
import { readyLevel } from '../common/risk';

export const norm = (s) => String(s || '').trim().toLowerCase();
const RANK = { red: 0, yellow: 1, green: 2, unknown: 3 };
export const worst = (...levels) => levels.reduce((a, b) => (RANK[b] < RANK[a] ? b : a), 'unknown');

const known = (level) => (level in RANK ? level : 'unknown');
const list = (parts) => (parts.length < 2 ? parts.join('') : `${parts.slice(0, -1).join(', ')} and ${parts[parts.length - 1]}`);

/** The answers worth worrying about, as one sentence. */
export function weakSpots(row, who) {
    const poor = [];
    if (row.sleep != null && row.sleep <= 4) poor.push(`slept badly (${row.sleep}/10)`);
    if (row.energy != null && row.energy <= 4) poor.push(`has little energy (${row.energy}/10)`);
    if (row.soreness >= 7) poor.push(`is very sore (${row.soreness}/10)`);
    if (row.mood != null && row.mood <= 4) poor.push(`feels low (${row.mood}/10)`);
    return poor.length ? `${who} ${list(poor)}.` : '';
}

/** One thing to do today, for when the assistant hasn't answered or was told too little. */
export function plainAdvice(row, level) {
    const v = (k, usual) => row?.[k] ?? usual;
    const tip = v('soreness', 0) >= 7 ? 'Ask where it hurts before training.'
        : v('sleep', 10) <= 4 ? 'Ask how they have been sleeping.'
            : v('energy', 10) <= 4 ? 'Check they have eaten and had enough water.'
                : v('mood', 10) <= 4 ? 'Have a quiet word with them.' : '';
    const plan = level === 'red' ? 'Give them rest or very light training today.'
        : level === 'yellow' ? 'Train them, but easier than usual.'
            : tip ? 'They can train. Ease off if they look tired.' : 'They can train as planned.';
    return tip ? `${plan} ${tip}` : plan;
}

/** Everything the dashboard says about one athlete today. */
export function today(athlete, checkins, insight, risk) {
    const row = checkins.find((c) => norm(c.athlete_name) === norm(athlete.name)) || null;
    const ready = insight?.metrics?.readiness ?? insight?.score ?? null;
    const rest = readyLevel(ready);
    const injury = known(risk?.risk_level);
    const danger = risk?.injury_risk_score ?? null;
    const level = worst(rest, injury);
    // A high injury risk calls for a step more care than the score alone.
    const plan = injury === 'red' && rest !== 'unknown' ? (rest === 'green' ? 'yellow' : 'red') : rest;
    const one = { athlete, row, ready, danger, rest, injury, level, plan, look: null };
    const hurt = injury === 'red' || injury === 'yellow';
    if (!hurt && rest !== 'red' && rest !== 'yellow') return one;

    // Whichever is worse is what put them here; a tie goes to the injury risk.
    const byInjury = injury === 'red' || (hurt && rest !== 'red');
    const load = risk?.acwr || 0;
    const words = insight?.coach_advice;
    return {
        ...one,
        look: {
            level: injury === 'red' || rest === 'red' ? 'red' : 'yellow',
            cause: byInjury ? `Injury risk ${danger ?? ''}`.trim() : `Ready to train: ${ready}/100`,
            reason: !row ? 'No check-in today. This is from earlier answers.'
                : weakSpots(row, athlete.name.split(' ')[0])
                || (load > 1.3 ? `Training is about ${Math.round((load - 1) * 20) * 5}% more than usual this week.` : '')
                || (byInjury ? 'There are warning signs. Keep an eye on them.' : 'Not fully recovered yet.'),
            advice: ready == null ? 'Ask how they feel before training.'
                : plan === rest && words && words !== 'No data yet' ? words : plainAdvice(row, plan),
        },
    };
}

/** Most pressing first: red before yellow, then how far both numbers are from fine. */
export const byUrgency = (a, b) => RANK[a.level] - RANK[b.level]
    || ((b.danger ?? 0) - (b.ready ?? 100)) - ((a.danger ?? 0) - (a.ready ?? 100))
    || a.athlete.name.localeCompare(b.athlete.name);

/** The average of one answer across everybody who gave it, or null. */
export function average(rows, key) {
    const given = rows.map((r) => r[key]).filter((n) => typeof n === 'number');
    return given.length ? given.reduce((a, b) => a + b, 0) / given.length : null;
}
