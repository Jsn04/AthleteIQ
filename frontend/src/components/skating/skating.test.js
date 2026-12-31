import { TextDecoder, TextEncoder } from 'util';
import { blockColour, clock, dose, keyOf, nextStep, outline, planText, shows, weekText, withDrill } from './lessons';
import { sessionPdf, weekPdf } from './planPdf';

// The PDF maker needs them, and the test browser has none.
Object.assign(global, { TextDecoder, TextEncoder });

const drill = (more = {}) => ({
  name: 'Boot taps', duration_min: 6, sets: 3, work: '20 seconds', rest: '30 seconds', work_sec: 20, rest_sec: 30, setup: 'A straight of 50 metres.',
  coaching_cue: 'Out, tap. Stay low', look_for: ['Boots: Touch every time.'], fix: [], lesson: 'taps', part: 'stride', ...more,
});
const plan = (n = 1) => ({
  session_title: 'Speed skating: Straights', level: 'beginner', kind: 'skate', coach_note: '', warning: 'Take care’s sake.', modifications: [{ athlete_name: 'Asha', modification: 'Easier.' }],
  blocks: [{ name: 'Straights', duration_min: 6 * n, drills: Array.from({ length: n }, () => drill()) }, { name: 'Cool-down', duration_min: 8, drills: [{ name: 'Slow laps', duration_min: 8, setup: 'Slowly.', coaching_cue: 'Breathe' }] }],
});
const week = { title: 'Week plan', level: 'beginner', note: 'Look who is ready.', days: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'].map((day, i) => ({ day, race: i === 6, sessions: i === 0 ? [plan()] : i === 2 ? [{ ...plan(), kind: 'off' }, plan(9)] : [] })) };

beforeEach(() => { global.fetch = jest.fn(() => Promise.reject(new Error('no pictures here'))); });

test('a set runs work, rest, work and then the next drill', () => {
  const d = drill({ sets: 2 });
  let s = { set: 1, phase: 'work' };
  s = nextStep(s, d); expect(s).toEqual({ set: 1, phase: 'rest' });
  s = nextStep(s, d); expect(s).toEqual({ set: 2, phase: 'work' });
  expect(nextStep(s, d)).toEqual({ done: true });
  expect(nextStep({ set: 1, phase: 'work' }, drill({ rest_sec: 0 }))).toEqual({ set: 2, phase: 'work' });
  expect(nextStep({ set: 1, phase: 'work' }, { duration_min: 5 })).toEqual({ done: true });
});

test('words and numbers a coach reads', () => {
  expect(dose(drill())).toBe('3 x 20 seconds, rest 30 seconds');
  expect(dose(drill({ rest: 'no rest' }))).toBe('3 x 20 seconds, no rest');
  expect(dose(drill({ sets: 1, work: '8 minutes', rest: 'no rest' }))).toBe('8 minutes');
  expect([clock(5), clock(90)]).toEqual(['0:05', '1:30']);
});

test('a swap changes one drill only', () => {
  const p = plan(2), q = withDrill(p, 0, 1, drill({ name: 'New' }));
  expect(q.blocks[0].drills.map(d => d.name)).toEqual(['Boot taps', 'New']);
  expect(p.blocks[0].drills[1].name).toBe('Boot taps');
});

test('shared messages hold the sets and the links', () => {
  expect(planText(plan(), 'https://x.y')).toContain('https://x.y/speed-skating/index.html#taps');
  expect(weekText(week, 'https://x.y')).toMatch(/\*Tuesday\*: rest\n/);
  expect(weekText(week, 'https://x.y')).toContain('*Sunday* (race)');
});

test('the PDFs are made even without pictures, a day on its own page', async () => {
  const one = await sessionPdf(plan(20), { academy: 'Team', origin: 'https://x.y' });
  expect(one.getNumberOfPages()).toBeGreaterThan(1);
  const w = await weekPdf(week, { origin: 'https://x.y' });
  expect(w.getNumberOfPages()).toBeGreaterThanOrEqual(4);
  const text = w.output();
  for (const t of ['Monday: Speed skating', 'Wednesday: Speed skating', '3 x 20 seconds']) expect(text).toContain(t);
});

const sprint = drill({ name: 'Half-lap sprints', lesson: undefined, training: 'halflap', show: 'stride', part: 'sprint', work: 'half a lap', work_sec: null });
const game = { name: 'Dog and the bone', duration_min: 8, training: 'dogbone', show: 'shift', part: 'game', setup: 'Two teams on two lines. '.repeat(12), safety: 'Nobody dives.', coaching_cue: 'Look up' };

test('sprints and games sit next to the drills, in the message and on paper', async () => {
  const p = { ...plan(), blocks: [...plan().blocks, { name: 'Sprints', duration_min: 6, objective: '', drills: [sprint] }, { name: 'Game', duration_min: 8, objective: '', drills: [game] }] };
  expect([keyOf(sprint), shows(sprint), keyOf(drill()), shows(drill())]).toEqual(['halflap', 'stride', 'taps', 'taps']);
  const text = planText(p, 'https://x.y');
  expect(text).toContain('3 x half a lap');
  expect(text).toContain('Two teams on two lines');
  expect(text).not.toContain('undefined');
  expect(new Set(p.blocks.map(blockColour)).size).toBe(4);
  const pdf = (await sessionPdf(p, { origin: 'https://x.y' })).output();
  for (const t of ['Half-lap sprints', 'Dog and the bone', 'Nobody dives']) expect(pdf).toContain(t);
});

test('the outline adds up to the session', () => {
  for (const duration of [45, 60, 75, 90]) for (const add of [[], ['sprint'], ['pace', 'game'], ['sprint', 'pace', 'game']]) {
    expect(outline({ span: 'session', duration, add }).reduce((n, x) => n + x[1], 0)).toBe(duration);
  }
  expect(outline({ span: 'off' }).reduce((n, x) => n + x[1], 0)).toBe(30);
});
