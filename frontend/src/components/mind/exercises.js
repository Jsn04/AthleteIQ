/** The guided breathing and focus exercises. `label` is shown, and read aloud where `voice` is set. */
export const EXERCISES = [
    {
        id: 'box',
        when: 'When you feel low on energy, or before a big session',
        moment: 'before',
        name: 'Box Breathing',
        tag: 'FOCUS',
        description: 'Used by Navy SEALs to reduce stress and sharpen focus.',
        rounds: 6,
        accentColor: '#6366f1',
        phases: [
            { label: 'Inhale', duration: 4, color: '#6366f1' },
            { label: 'Hold', duration: 4, color: '#8b5cf6' },
            { label: 'Exhale', duration: 4, color: '#06b6d4' },
            { label: 'Hold', duration: 4, color: '#8b5cf6' },
        ],
    },
    {
        id: '478',
        when: 'When you slept badly or feel nervous',
        moment: 'sleep',
        name: '4-7-8 Breathing',
        tag: 'CALM',
        description: "Dr. Andrew Weil's technique for anxiety relief and sleep.",
        rounds: 4,
        accentColor: '#8b5cf6',
        phases: [
            { label: 'Inhale', duration: 4, color: '#6366f1' },
            { label: 'Hold', duration: 7, color: '#8b5cf6' },
            { label: 'Exhale', duration: 8, color: '#06b6d4' },
        ],
    },
    {
        id: 'sigh',
        when: 'When you are stressed and have one minute',
        moment: 'calm',
        name: 'Physiological Sigh',
        tag: 'RESET',
        description: 'A double breath in and a long breath out. Stanford research found it calms quickly.',
        rounds: 5,
        accentColor: '#06b6d4',
        phases: [
            { label: 'Inhale deeply', duration: 3, color: '#6366f1' },
            { label: 'Sniff to top up', duration: 1, color: '#818cf8' },
            { label: 'Long exhale', duration: 6, color: '#06b6d4' },
        ],
    },
    {
        id: 'bodyscan',
        when: 'When you are sore or feel tight',
        moment: 'sleep', voice: true, steps: ['Settle', 'Feet', 'Calves', 'Thighs', 'Hips and core', 'Chest', 'Arms and hands', 'Neck and face', 'Whole body'],
        name: 'Body Scan',
        tag: 'RELEASE',
        description: 'Sports psych technique to release tension before competition.',
        rounds: 1,
        accentColor: '#10b981',
        phases: [
            { label: 'Find a comfortable position and close your eyes. Take a slow breath in through your nose... and release it gently. Let your body begin to settle.', duration: 12, color: '#10b981' },
            { label: 'Bring your attention down to your feet. Feel the weight of them. Let every muscle in your feet soften and release completely.', duration: 10, color: '#10b981' },
            { label: 'Now move up to your calves and shins. Notice any tightness there. With your next exhale, let that tension melt away.', duration: 10, color: '#10b981' },
            { label: 'Shift your focus to your thighs. Let them feel heavy. Imagine them sinking downward, fully relaxed and at ease.', duration: 10, color: '#10b981' },
            { label: 'Now your hips and core. This is where athletes hold a lot of stress. Consciously release it now. Let your lower body go completely limp.', duration: 12, color: '#10b981' },
            { label: 'Bring awareness to your chest. Let your breathing slow naturally. Feel your chest rise... and fall... rise... and fall. Open and easy.', duration: 12, color: '#10b981' },
            { label: 'Your arms and hands now. Let your shoulders drop away from your ears. Uncurl your fingers. Let your arms hang loose and heavy.', duration: 10, color: '#10b981' },
            { label: 'Soften your neck. Unclench your jaw. Let your tongue relax away from the roof of your mouth. Your face is completely at rest.', duration: 10, color: '#10b981' },
            { label: 'Your whole body is now relaxed. You are calm, present, and in control. Carry this stillness with you into your performance.', duration: 12, color: '#10b981' },
        ],
    },
    {
        id: 'visualise',
        when: 'When you feel down, or a competition is close',
        moment: 'before', voice: true, steps: ['Three breaths', 'Arrive', 'Warm up', 'Step in', 'Your technique', 'A hard moment', 'Finish strong', 'Ready'],
        name: 'Pre-Competition Visualisation',
        tag: 'PERFORM',
        description: 'Used by Olympic athletes. Go through your perfect performance in your head.',
        rounds: 1,
        accentColor: '#f59e0b',
        phases: [
            { label: 'Close your eyes. Take three slow, deep breaths. You are safe. You are prepared. This moment belongs to you.', duration: 12, color: '#f59e0b' },
            { label: 'Picture yourself arriving at your competition venue. Notice the atmosphere. The sounds, the energy. You feel calm and completely ready.', duration: 12, color: '#f59e0b' },
            { label: 'See yourself in your warm-up. Your body feels fluid and strong. Every movement is smooth and effortless. This is your body at its best.', duration: 12, color: '#f59e0b' },
            { label: 'Now step into your performance. Feel the ground beneath you. Your breathing is controlled. Your mind is sharp and focused on this moment only.', duration: 14, color: '#f59e0b' },
            { label: 'See yourself executing your technique flawlessly. Every detail is perfect. Your training is showing. You have done this a thousand times before.', duration: 14, color: '#f59e0b' },
            { label: 'You encounter a difficult moment. And you respond with composure. You adapt. You push through. Nothing can break your focus today.', duration: 12, color: '#f59e0b' },
            { label: 'See yourself finishing strong. Every ounce of effort poured in. The performance you trained for. Feel the satisfaction of giving everything you have.', duration: 14, color: '#f59e0b' },
            { label: 'Take a deep breath in... and slowly out. Open your awareness. You are ready. Your mind and body are aligned. Go perform.', duration: 12, color: '#f59e0b' },
        ],
    },
];

/** What to call each part on the page: the spoken sentences have a short name. */
export const stepName = (ex, i) => ex.steps?.[i] || ex.phases[i].label;
export const secondsOf = (ex) => ex.rounds * ex.phases.reduce((n, p) => n + p.duration, 0);
export const lengthOf = (ex) => { const s = secondsOf(ex); return s < 60 ? `${s} sec` : `${Math.round(s / 60)} min`; };

export const MOMENTS = [['all', 'All'], ['before', 'Before training'], ['calm', 'Calm down'], ['sleep', 'Rest and sleep']];

/** The two that fit today's answers best, best first. */
export function suggest(answers) {
    const one = (id) => EXERCISES.find((e) => e.id === id);
    if (!answers) return [one('box'), one('478')];
    const { mood = 5, energy = 5, sleep = 5, soreness = 5 } = answers;
    const fit = {
        box: (10 - energy) * 1.5 + (10 - mood) * 0.5,
        478: (10 - sleep) * 2 + (10 - mood) * 0.5,
        sigh: soreness + (10 - mood) * 0.5,
        bodyscan: soreness * 1.5 + (10 - energy) * 0.5,
        visualise: (10 - mood) * 1.5 + (10 - energy) * 0.5,
    };
    return Object.keys(fit).sort((a, b) => fit[b] - fit[a]).slice(0, 2).map(one);
}
