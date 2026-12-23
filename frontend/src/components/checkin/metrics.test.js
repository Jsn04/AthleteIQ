import { METRICS, checkedInToday, readHistory, wordFor } from './metrics';

const ago = (days) => { const d = new Date(); d.setDate(d.getDate() - days); return d.toISOString(); };

test('a check-in today sends the athlete to their dashboard, an older one does not', () => {
    expect(checkedInToday([{ created_at: ago(0) }, { created_at: ago(1) }])).toBe(true);
    expect(checkedInToday([{ created_at: ago(1) }])).toBe(false);
    expect(checkedInToday([])).toBe(false);
    expect(checkedInToday(undefined)).toBe(false);
});

test("a trainer's log is not the member's own check-in", () => {
    expect(checkedInToday([{ created_at: ago(0), logged_by: 'trainer' }])).toBe(false);
});

test('today is kept apart from what it is compared with', () => {
    const past = readHistory([{ energy: 9, created_at: ago(0) }, { energy: 4, created_at: ago(1) }]);
    expect(past.before).toHaveLength(1);
    expect(past.before[0].energy).toBe(4);
});

test('every number has words', () => {
    METRICS.forEach((m) => { for (let n = 1; n <= 10; n += 1) expect(wordFor(m, n)).toBeTruthy(); });
});
