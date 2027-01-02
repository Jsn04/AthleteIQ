// The made-up squad on the public pages, worked out by the same rules as a real one.
import { today } from '../../components/squad/squad';
import { standing } from '../../components/squad/standing';

const ROWS = [
    ['Aarav Deshmukh', 'Football', [3, 3, 8, 5], 41, 72], ['Ira Kulkarni', 'Badminton', [5, 4, 7, 6], 52, 48], ['Kabir Sethi', 'Cricket', [6, 4, 5, 4], 57, 33],
    ['Meher Gill', 'Athletics', [8, 8, 3, 8], 82, 18], ['Rohan Pillai', 'Basketball', [7, 7, 4, 8], 74, 25], ['Tara Bose', 'Swimming', [9, 8, 2, 9], 91, 12],
    ['Vihaan Shetty', 'Football', [7, 8, 4, 7], 77, 22], ['Anaya Joshi', 'Tennis', [8, 7, 3, 8], 80, 20], ['Yash Thakur', 'Cricket', [7, 6, 4, 7], 66, 44], ['Diya Menon', 'Skating', null, 69, 31],
];
const level = (n) => (n >= 70 ? 'red' : n >= 40 ? 'yellow' : 'green');

export const SQUAD = ROWS.map(([name, sport, a, ready, danger], id) => {
    const row = a && { athlete_name: name, energy: a[0], sleep: a[1], soreness: a[2], mood: a[3] };
    const p = today({ id, name, sport }, row ? [row] : [], { score: ready }, { risk_level: level(danger), injury_risk_score: danger });
    return { ...p, spot: standing(p.ready, p.plan) };
});

export const DO = { red: 'Rest', yellow: 'Go easier', green: 'Train' };

/** What a coach would read about one of them. */
export function story(p) {
    const first = p.athlete.name.split(' ')[0];
    if (p.look) return `${p.look.reason} ${p.look.advice}`;
    if (!p.row) return `${first} has not checked in yet. This score is from earlier answers.`;
    return `${first} slept well and feels fresh. Train as planned.`;
}
