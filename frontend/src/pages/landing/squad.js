// The made-up squads on the public pages, one for every sport, worked out by the same rules as a real one.
import { readyLevel } from '../../components/common/risk';
import { today } from '../../components/squad/squad';
import { standing } from '../../components/squad/standing';

/** sport, two parts of a session, and a result: name, unit, six values, lower is better. */
const SCENES = [
    ['Cricket', ['Net bowling', 'Fielding drills'], ['Bowling speed', 'km/h', [118, 119, 121, 120, 123, 126]]],
    ['Football', ['Passing drills', 'Small games'], ['30 m sprint', 's', [4.62, 4.6, 4.55, 4.56, 4.48, 4.41], 1]],
    ['Badminton', ['Net play', 'Footwork'], ['Smash speed', 'km/h', [212, 218, 221, 220, 229, 236]]],
    ['Basketball', ['Shooting', 'Half court game'], ['Free throws made', '%', [61, 63, 66, 65, 70, 74]]],
    ['Swimming', ['Pull sets', 'Kick sets'], ['100 m free', 's', [64.8, 64.3, 63.9, 64, 63.1, 62.4], 1]],
    ['Athletics', ['Block starts', 'Tempo runs'], ['200 m', 's', [27.4, 27.2, 26.9, 27, 26.3, 25.9], 1]],
    ['Skating', ['Corners', 'Sprints'], ['500 m', 's', [52.6, 52.1, 51.7, 51.8, 50.9, 50.2], 1]],
    ['Tennis', ['Serving', 'Rallies'], ['First serves in', '%', [52, 54, 57, 56, 60, 63]]],
    ['Gymnastics', ['Bar work', 'Floor routine'], ['Routine score', '', [10.8, 11, 11.3, 11.2, 11.7, 12.1]]],
    ['Volleyball', ['Setting', 'Block and dig'], ['Jump reach', 'cm', [274, 275, 277, 277, 280, 283]]],
    ['Kabaddi', ['Raid entries', 'Chain holds'], ['Raid points a match', '', [5, 5, 6, 6, 8, 9]]],
    ['Wrestling', ['Takedowns', 'Mat control'], ['Deadlift', 'kg', [95, 97.5, 102.5, 102.5, 107.5, 112.5]]],
    ['Boxing', ['Pad work', 'Footwork rounds'], ['Punches a minute', '', [68, 70, 74, 73, 79, 84]]],
    ['Cycling', ['Hill repeats', 'Steady ride'], ['20 minute power', 'W', [198, 202, 207, 206, 214, 221]]],
    ['Gym and fitness', ['Squats', 'Rows'], ['Squat', 'kg', [70, 72.5, 77.5, 77.5, 82.5, 87.5]]],
].map(([sport, drills, [name, unit, values, low]]) => ({ sport, drills, result: { name, unit, values, low: !!low } }));
export default SCENES;

const PEOPLE = ['Aarav Deshmukh', 'Ira Kulkarni', 'Kabir Sethi', 'Meher Gill', 'Rohan Pillai', 'Tara Bose', 'Vihaan Shetty', 'Anaya Joshi', 'Yash Thakur', 'Diya Menon', 'Neel Chavan', 'Sara Khanna'];
// energy, sleep, soreness, mood, then ready to train and injury risk
const ANSWERS = [[3, 3, 8, 5, 41, 72], [8, 8, 3, 8, 82, 18], [5, 4, 7, 6, 52, 48], [9, 8, 2, 9, 91, 12], [7, 7, 4, 8, 74, 25], [6, 4, 5, 4, 57, 33], [7, 8, 4, 7, 77, 22], [7, 6, 4, 7, 66, 44]];
const risk = (n) => (n >= 70 ? 'red' : n >= 40 ? 'yellow' : 'green');

function person(id, name, [energy, sleep, soreness, mood, ready, danger]) {
    const row = { athlete_name: name, energy, sleep, soreness, mood };
    const p = today({ id, name }, [row], { score: ready }, { risk_level: risk(danger), injury_risk_score: danger });
    return { ...p, spot: standing(p.ready, p.plan) };
}

/** The squad of one sport. The names and who has which answers change with it. */
export const squadOf = (n, size = 6) => Array.from({ length: size }, (_, i) => person(i, PEOPLE[(n * 5 + i) % PEOPLE.length], ANSWERS[(i + n * 3) % ANSWERS.length]));
export const SQUAD = squadOf(0, 8);

/** The visitor, from the four answers they gave on the page. The real score also looks at training and at their own usual. */
export function visitor({ energy, sleep, soreness, mood }) {
    const ready = Math.round(((energy + sleep + (11 - soreness) + mood) / 40) * 100);
    return person('you', 'You', [energy, sleep, soreness, mood, ready, 10]);
}

export const DO = { red: 'Rest', yellow: 'Go easier', green: 'Train' };

/** What a coach would read about one of them. */
export function story(p) {
    const you = p.athlete.id === 'you';
    const first = p.athlete.name.split(' ')[0];
    if (you) return { green: 'Your answers look good, so you would train as planned.', yellow: 'Your answers are a bit low, so your coach would take it easier with you today.', red: 'Your answers are low. Your coach would give you rest and ask how you are.' }[readyLevel(p.ready)];
    if (p.look) return `${p.look.reason} ${p.look.advice}`;
    return `${first} slept well and feels fresh. Train as planned.`;
}

/** Train, go easier, rest. The only colours on the front page besides the accent, and only where they mean this. */
export const TONE = { green: 'rgb(var(--go))', yellow: 'rgb(var(--easy))', red: 'rgb(var(--rest))', unknown: 'rgb(var(--soft))' };
/** The same three as filled shapes, which can be brighter than words on a light page. */
export const FILL = { green: 'rgb(var(--go-fill))', yellow: 'rgb(var(--easy-fill))', red: 'rgb(var(--rest-fill))', unknown: 'rgb(var(--soft))' };
