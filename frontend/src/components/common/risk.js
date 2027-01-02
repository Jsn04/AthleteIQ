// The colour of a ready to train score, the same everywhere. The server
// (backend/alert_thresholds.py) and the app (verdict.dart) use these steps.
export const readyLevel = (score) => {
    if (score == null || Number.isNaN(Number(score))) return 'unknown';
    return score >= 60 ? 'green' : score >= 45 ? 'yellow' : 'red';
};
export const LEVEL_TEXT = { green: 'text-emerald-400', yellow: 'text-amber-400', red: 'text-rose-400', unknown: 'text-gray-400' };
export const LEVEL_FILL = { green: '#10b981', yellow: '#f59e0b', red: '#f43f5e', unknown: '#6366f1' };
export const readyText = (score) => LEVEL_TEXT[readyLevel(score)];
export const readyFill = (score) => LEVEL_FILL[readyLevel(score)];
export const levelText = (level) => LEVEL_TEXT[level] || LEVEL_TEXT.unknown;

/**
 * One answer next to the athlete's own average, as [arrow, words]. The server's
 * "low" and "below" mean worse than usual, and for soreness worse is higher.
 */
export function comparedToUsual(metric, status) {
    const sore = metric === 'soreness';
    if (status === 'below') return sore ? ['↑', 'much sorer than usual'] : ['↓', 'well below usual'];
    if (status === 'low') return sore ? ['↗', 'a bit sorer than usual'] : ['↘', 'a bit below usual'];
    if (status === 'above') return sore ? ['↓', 'less sore than usual'] : ['↑', 'above usual'];
    return ['↔', 'as usual'];
}
