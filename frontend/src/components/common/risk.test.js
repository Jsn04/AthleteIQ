import { readyFill, readyLevel, readyText } from './risk';

test('a ready score has one colour', () => {
    expect([98, 60, 59, 45, 44, 0, null, undefined].map(readyLevel))
        .toEqual(['green', 'green', 'yellow', 'yellow', 'red', 'red', 'unknown', 'unknown']);
    expect(readyText(54)).toBe('text-amber-400');
    expect(readyFill(30)).toBe('#f43f5e');
});
