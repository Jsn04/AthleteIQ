import { along } from './Lane';

const PARTS = [{ from: 0, to: 40, share: 0.4 }, { from: 40, to: 70, share: 0.3 }, { from: 70, to: 100, share: 0.3 }];

test('a value sits in its own part of the line', () => {
    expect(along(PARTS, 20)).toBeCloseTo(0.2);
    expect(along(PARTS, 40)).toBeCloseTo(0.4);
    expect(along(PARTS, 55)).toBeCloseTo(0.55);
    expect(along(PARTS, 100)).toBeCloseTo(1);
    expect(along(PARTS, 250)).toBeCloseTo(1);
});
