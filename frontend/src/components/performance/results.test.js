import { from, headline, parsed, shown } from './results';

test('results read the way people say them', () => {
    expect(shown(47.9, 'sec')).toBe('47.9 sec');
    expect(shown(65.3, 'sec')).toBe('1:05.3');
    expect(shown(40, 'kg')).toBe('40 kg');
    expect(shown(4.67, '/5')).toBe('4.7 out of 5');
});

test('times can be typed as a clock', () => {
    expect(parsed('1:05.3', 'sec')).toBeCloseTo(65.3);
    expect(parsed('47,9', 'sec')).toBe(47.9);
    expect(parsed('1:05', 'kg')).toBeNull();
    for (const bad of ['', 'fast', '0', '-3', '1:75']) expect(parsed(bad, 'sec')).toBeNull();
});

test('a shorter time is called faster', () => {
    const r = { unit: 'sec', then: 52, now: 48, percent: 7.7, direction: 'better' };
    expect(headline(r)).toBe('7.7% faster');
    expect(from(r)).toBe('From 52 sec to 48 sec');
    expect(headline({ ...r, unit: 'kg', direction: 'worse' })).toBe('7.7% lower');
    expect(headline({ ...r, direction: 'new' })).toBe('First result');
});
