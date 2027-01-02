import { pack, shortNames, standing } from './standing';

test('an athlete stands where their score puts them, unless an injury holds them back', () => {
    expect(standing(80, 'green')).toEqual({ zone: 'green', at: 0.5, held: false });
    expect(standing(75, 'yellow')).toEqual({ zone: 'yellow', at: 1, held: true });
    expect(standing(50, 'red')).toEqual({ zone: 'red', at: 1, held: true });
    expect(standing(null, 'unknown')).toBeNull();
});

test('two athletes with one first name can be told apart', () => {
    expect(shortNames(['Asha Rao', 'Asha Iyer', 'Dev Patel'])).toEqual({ 'Asha Rao': 'Asha R', 'Asha Iyer': 'Asha I', 'Dev Patel': 'Dev' });
});

test('no name tag covers another, and each stays in its zone', () => {
    const tags = Array.from({ length: 60 }, (_, id) => ({ id, zone: id % 3 ? 'green' : 'yellow', at: (id % 7) / 7, w: 90 }));
    const { spots } = pack(tags, 1000);
    tags.forEach((a) => {
        const p = spots[a.id];
        expect(p.x).toBeGreaterThanOrEqual(a.zone === 'green' ? 540 : 240);
        expect(p.x + 90).toBeLessThanOrEqual(a.zone === 'green' ? 1000 : 540);
        tags.filter((b) => b.id > a.id && spots[b.id].row === p.row).forEach((b) => expect(Math.abs(spots[b.id].x - p.x)).toBeGreaterThanOrEqual(98));
    });
});
