import { average, byUrgency, today, weakSpots } from './squad';

const insight = (readiness, coach_advice) => ({ metrics: { readiness }, coach_advice });
const risk = (injury_risk_score, acwr) => ({ injury_risk_score, acwr, risk_level: injury_risk_score >= 70 ? 'red' : injury_risk_score >= 40 ? 'yellow' : 'green' });
const sore = { athlete_name: 'dummy ', energy: 3, sleep: 5, soreness: 8, mood: 3 };
const fine = { athlete_name: 'Swarali', energy: 7, sleep: 6, soreness: 4, mood: 6 };
const of = (name, ...rest) => today({ name }, [sore, fine], ...rest);

test('a high injury risk says so, with the reason and more care than the score alone', () => {
    const one = of('Dummy', insight(54, 'Train as planned.'), risk(80));
    expect(one.level).toBe('red');
    expect(one.look).toMatchObject({ level: 'red', cause: 'Injury risk 80' });
    expect(one.look.reason).toBe('Dummy has little energy (3/10), is very sore (8/10) and feels low (3/10).');
    expect(one.look.advice).toMatch(/^Give them rest/);
});

test('a low score is named, not the injury number, and the assistant is quoted when it fits', () => {
    const one = of('Swarali', insight(48, 'Keep it light.'), risk(25));
    expect(one.look).toEqual({ level: 'yellow', cause: 'Ready to train: 48/100', reason: 'Not fully recovered yet.', advice: 'Keep it light.' });
});

test('nobody who is fine, or has no score, is on the list', () => {
    expect(of('Swarali', insight(72), risk(16)).look).toBeNull();
    expect(of('New', { score: null }, { injury_risk_score: null, risk_level: 'unknown' })).toMatchObject({ level: 'unknown', look: null, row: null });
    expect(of('Swarali', null, undefined).level).toBe('unknown');
});

test('somebody flagged who has not checked in says where it comes from', () => {
    expect(of('Asha', insight(50), risk(45)).look.reason).toMatch(/^No check-in today/);
    expect(of('Swarali', insight(65), risk(45, 1.4)).look.reason).toBe('Training is about 40% more than usual this week.');
});

test('the most pressing comes first', () => {
    const all = [of('Calm', insight(80), risk(10)), of('Nobody', null, null), of('B', insight(55), risk(20)), of('A', insight(38), risk(42)), of('Dummy', insight(54), risk(80))];
    expect(all.sort(byUrgency).map((o) => o.athlete.name)).toEqual(['Dummy', 'A', 'B', 'Calm', 'Nobody']);
    expect(average([sore, fine, {}], 'energy')).toBe(5);
    expect(average([], 'energy')).toBeNull();
    expect(weakSpots(fine, 'X')).toBe('');
});
