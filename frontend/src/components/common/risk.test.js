import { comparedToUsual, readyFill, readyLevel, readyText } from './risk';

test('a ready score has one colour', () => {
    expect([98, 60, 59, 45, 44, 0, null, undefined].map(readyLevel))
        .toEqual(['green', 'green', 'yellow', 'yellow', 'red', 'red', 'unknown', 'unknown']);
    expect(readyText(54)).toBe('text-amber-400');
    expect(readyFill(30)).toBe('#f43f5e');
});

test('sorer than usual is never called low', () => {
    expect(comparedToUsual('soreness', 'low')).toEqual(['↗', 'a bit sorer than usual']);
    expect(comparedToUsual('soreness', 'below')[1]).toBe('much sorer than usual');
    expect(comparedToUsual('soreness', 'above')[1]).toBe('less sore than usual');
    expect(comparedToUsual('sleep', 'low')).toEqual(['↘', 'a bit below usual']);
    expect(comparedToUsual('mood', 'normal')[1]).toBe('as usual');
});
