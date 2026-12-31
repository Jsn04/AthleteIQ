/** The speed skating lessons: a page of our own site with every drill in 3D and notes for the coach. */
export const LESSONS = '/speed-skating/index.html';
export const lessonLink = key => `${LESSONS}#${key}`;
export const picture = key => `/speed-skating/thumbs/${key}.jpg`;            // light, for the PDFs
export const screenPicture = key => `/speed-skating/shots/${key}.jpg`;       // dark, like the 3D
export const player = key => `/speed-skating/drill.html?d=${key}`;

export const LEVEL_NAMES = { beginner: 'Beginner', intermediate: 'Intermediate', advanced: 'Advanced' };

/** "4 x 20 seconds, rest 30 seconds" */
export const dose = d => `${d.sets} x ${d.work}${d.rest === 'no rest' ? ', no rest' : `, rest ${d.rest}`}`;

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
      if (d.lesson) msg += `   ${dose(d)}\n   ${origin}${lessonLink(d.lesson)}\n`;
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
