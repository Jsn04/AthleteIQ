/** The speed skating lessons: a page of our own site with every drill in 3D and notes for the coach. */
export const LESSONS = '/speed-skating/index.html';
export const lessonLink = key => `${LESSONS}#${key}`;
export const picture = key => `/speed-skating/thumbs/${key}.jpg`;            // light, for the PDFs
export const screenPicture = key => `/speed-skating/shots/${key}.jpg`;       // dark, like the 3D
export const player = key => `/speed-skating/drill.html?d=${key}`;

export const LEVEL_NAMES = { beginner: 'Beginner', intermediate: 'Intermediate', advanced: 'Advanced' };

/** "4 x 20 seconds, rest 30 seconds", or just "8 minutes" for one long skate */
export const dose = d => (d.sets === 1 && d.rest === 'no rest' ? d.work : `${d.sets} x ${d.work}${d.rest === 'no rest' ? ', no rest' : `, rest ${d.rest}`}`);

/** What a drill, a set of sprints or a game is known by, and the drill whose picture goes with it. */
export const keyOf = d => d.lesson || d.training;
export const shows = d => d.lesson || d.show;

/** What a coach can add to the drills. */
export const EXTRAS = [
  { value: 'sprint', label: 'Sprints', say: 'Half a lap, 1 lap and 2 laps at full speed, with full rest.', show: 'full', colour: '#eeeefa' },
  { value: 'pace', label: 'Leading and pacing', say: 'Long skating in a line. Everybody learns to lead.', show: 'glide', colour: '#a3a5c2' },
  { value: 'game', label: 'Games', say: 'Dog and the bone, lap relay, sharks and fish and more.', show: 'snake', colour: '#7c7ea3' },
];
const COLOURS = { warm: '#555770', drills: '#4f46e5', cool: '#3a3c5c' };

/** One shade for each kind of block, the same everywhere. The drills have the accent. */
export function blockColour(block) {
  const part = block.drills?.find(d => d.part)?.part;
  const extra = EXTRAS.find(e => e.value === part);
  if (extra) return extra.colour;
  if (/ool-down/.test(block.name)) return COLOURS.cool;
  if (block.name === 'Strength') return EXTRAS[0].colour;
  return part && !/^Warm/.test(block.name) ? COLOURS.drills : COLOURS.warm;
}

/** About how a session will be split, before it is built. The server does the real sums (speed_plan.py). */
export function outline({ span, duration, add }) {
  if (span === 'off') return [['Warm-up', 9, COLOURS.warm], ['Skating in shoes', 8, COLOURS.drills], ['Strength', 6, EXTRAS[0].colour], ['Middle and cool-down', 7, COLOURS.cool]];
  const share = { drills: 1, sprint: 1, pace: 1.2, game: 0.6 }, room = duration - 10;
  const all = 1 + add.reduce((n, e) => n + share[e], 0);
  const extras = EXTRAS.filter(e => add.includes(e.value)).map(e => [e.label === 'Games' ? 'Game' : e.label, Math.round((room * share[e.value]) / all), e.colour]);
  return [['Free laps', 5, COLOURS.warm], ['Drills', room - extras.reduce((n, e) => n + e[1], 0), COLOURS.drills], ...extras, ['Slow laps the other way', 5, COLOURS.cool]];
}

export const minutesOf = plan => plan.blocks.reduce((sum, b) => sum + b.duration_min, 0);

/** Every drill of a session in order, with the block it belongs to. */
export const drillsOf = plan => plan.blocks.flatMap((b, block) => b.drills.map((drill, i) => ({ drill, block, i, blockName: b.name })));

/** The same plan with one drill changed. */
export const withDrill = (plan, block, i, drill) => ({
  ...plan,
  blocks: plan.blocks.map((b, bi) => (bi !== block ? b : { ...b, drills: b.drills.map((d, di) => (di === i ? drill : d)) })),
});

export const clock = s => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;

/** What to do next in a set: work, rest or the next drill. Kept apart from the screen so it can be tested. */
export function nextStep({ set, phase }, drill) {
  if (!drill.sets) return { done: true };
  if (phase === 'work') {
    if (set >= drill.sets) return { done: true };
    return drill.rest_sec === 0 ? { set: set + 1, phase: 'work' } : { set, phase: 'rest' };
  }
  return { set: set + 1, phase: 'work' };
}

export function planText(plan, origin = window.location.origin) {
  let msg = `*${plan.session_title}*\n${LEVEL_NAMES[plan.level]}, ${minutesOf(plan)} min\n\n`;
  plan.blocks.forEach(b => {
    msg += `*${b.name}, ${b.duration_min} min*\n`;
    b.drills.forEach(d => {
      msg += `• ${d.name} (${d.duration_min} min)\n`;
      if (d.sets) msg += `   ${dose(d)}\n`;
      if (d.lesson) msg += `   ${origin}${lessonLink(d.lesson)}\n`;
      if (d.part === 'game') msg += `   ${d.setup}\n`;
    });
    msg += '\n';
  });
  return msg;
}

export function weekText(week, origin = window.location.origin) {
  let msg = `*Week plan, ${LEVEL_NAMES[week.level].toLowerCase()}*\n\n`;
  week.days.forEach(d => {
    msg += `*${d.day}*${d.race ? ' (race)' : ''}: `;
    msg += d.sessions.length ? `${d.sessions.map(s => `${s.session_title} (${minutesOf(s)} min)`).join(' + ')}\n` : 'rest\n';
  });
  return `${msg}\nAll drills in 3D: ${origin}${LESSONS}`;
}
