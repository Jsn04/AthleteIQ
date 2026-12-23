/**
 * The four check-in ratings: what is asked, what each number means, and what
 * to say about it. The words matter as much as the slider. When everyone
 * reads "7" the same way, the readiness score built on it is worth more.
 *
 * `words` covers 1-2, 3-4, 5-6, 7-8 and 9-10. For soreness, high is bad.
 */
export const METRICS = [
    {
        key: 'energy', label: 'Energy', ask: 'How much energy do you have right now?',
        color: 'text-blue-400', track: '#3b82f6', low: 'Drained', high: 'Full of energy',
        words: ['Running on empty', 'Tired', 'Okay', 'Good', 'Full of energy'],
        why: 'Low energy for several days is often the first sign of too much training.',
        icon: 'M13 2 4 14h7l-1 8 9-12h-7z',
    },
    {
        key: 'sleep', label: 'Sleep', ask: 'How well did you sleep last night?',
        color: 'text-purple-400', track: '#a855f7', low: 'Barely slept', high: 'Slept great',
        words: ['Barely slept', 'Restless', 'Okay', 'Slept well', 'Slept great'],
        why: 'Sleep is when your body repairs itself after training.',
        icon: 'M20 14.5A8.5 8.5 0 0 1 9.5 4 8.5 8.5 0 1 0 20 14.5z',
    },
    {
        key: 'soreness', label: 'Soreness', ask: 'How sore does your body feel?', highIsBad: true,
        color: 'text-red-400', track: '#ef4444', low: 'Not sore', high: 'Very sore',
        words: ['Fresh', 'A little sore', 'Noticeably sore', 'Very sore', 'Hurts to move'],
        why: 'Soreness that keeps climbing is an early warning for injury.',
        icon: 'M3 12h4l2.5-6 4.5 12 2.5-6H21',
        line: true,
    },
    {
        key: 'mood', label: 'Mood', ask: 'How is your mood today?',
        color: 'text-yellow-400', track: '#eab308', low: 'Really low', high: 'Feeling great',
        words: ['Really low', 'A bit down', 'Okay', 'Good', 'Feeling great'],
        why: 'Stress outside sport slows recovery too, so it counts.',
        icon: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM8.5 14.5s1.2 2 3.5 2 3.5-2 3.5-2M9 9.5v.5M15 9.5v.5',
        line: true,
    },
];

export const wordFor = (metric, value) => metric.words[Math.ceil(value / 2) - 1];

export const BODY_PARTS = ['Neck', 'Shoulder', 'Arm', 'Wrist', 'Back', 'Hip', 'Groin', 'Hamstring', 'Thigh', 'Knee', 'Calf', 'Ankle', 'Foot'];
export const REASONS = ['New pain', 'Feeling ill', 'Exams or school stress', 'Travelled', 'Skipped a meal', 'Competition soon'];

/** Days the baseline needs before an athlete is compared with themselves. */
export const BASELINE_DAYS = 14;

const localDay = (d) => new Date(d).toLocaleDateString('en-CA');

/** What earlier check-ins say: newest first, without today's or a trainer's. */
export function readHistory(history) {
    const own = history.filter((h) => h.logged_by !== 'trainer');
    const today = localDay(Date.now());
    const before = own.filter((h) => localDay(h.created_at) !== today);
    const days = new Set(own.map((h) => localDay(h.created_at)));

    let streak = 0;
    const day = new Date();
    if (!days.has(localDay(day))) day.setDate(day.getDate() - 1); // today is still to come
    while (days.has(localDay(day))) {
        streak += 1;
        day.setDate(day.getDate() - 1);
    }
    return {
        before,
        streak,
        total: own.length,
        todays: own.find((h) => localDay(h.created_at) === today) || null,
    };
}

/** Their average over the last seven check-ins, once there are three. */
export function usual(before, key) {
    const vals = before.slice(0, 7).map((h) => h[key]).filter((v) => v != null);
    return vals.length >= 3 ? vals.reduce((a, b) => a + b, 0) / vals.length : null;
}

/** Today against the usual: { text, tone } with tone good, bad or same. */
export function compare(metric, value, average) {
    if (average == null) return null;
    const gap = value - average;
    if (Math.abs(gap) < 1) return { text: 'About your usual', tone: 'same' };
    const better = metric.highIsBad ? gap < 0 : gap > 0;
    const size = Math.round(Math.abs(gap) * 10) / 10;
    return { text: `${size} ${gap > 0 ? 'above' : 'below'} your usual`, tone: better ? 'good' : 'bad' };
}

export const TONE = { good: 'text-emerald-400', bad: 'text-amber-400', same: 'text-gray-400' };

/** One thing worth doing about today's answers, the most pressing first. */
export function advice(form, reasons, coach) {
    if (reasons.includes('New pain') || form.soreness >= 9) return `Speak to your ${coach} before you train, and don't push through pain.`;
    if (reasons.includes('Feeling ill')) return `Tell your ${coach} you're unwell before you train. Rest may be the better session today.`;
    if (form.soreness >= 7) return `Take a longer warm-up and tell your ${coach} which part is sore.`;
    if (form.sleep <= 4) return 'Go a little easier today if you can, and aim for an earlier night.';
    if (form.energy <= 4) return "Have some food and water before training. If it doesn't lift, say so.";
    if (form.mood <= 4) return `Rough days happen. A short breathing exercise in Meditate can help, and so can talking to your ${coach} or someone at home.`;
    return 'Nothing stands out today. Have a good session.';
}
