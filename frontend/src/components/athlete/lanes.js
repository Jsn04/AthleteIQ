// The lines a number is shown on. The steps are the ones in backend/alert_thresholds.py.
import { LEVEL_FILL } from '../common/risk';
import { ZONES } from '../squad/standing';

export const READY = ZONES.map((z) => ({ ...z, color: LEVEL_FILL[z.key] }));
export const INJURY = [
    { key: 'green', label: 'Low', from: 0, to: 40, share: 0.4, color: LEVEL_FILL.green },
    { key: 'yellow', label: 'Careful', from: 40, to: 70, share: 0.3, color: LEVEL_FILL.yellow },
    { key: 'red', label: 'High', from: 70, to: 100, share: 0.3, color: LEVEL_FILL.red },
];
export const LOAD = [
    { key: 'less', label: 'Less', from: 0, to: 0.8, share: 0.3, color: LEVEL_FILL.yellow },
    { key: 'usual', label: 'Usual', from: 0.8, to: 1.3, share: 0.36, color: LEVEL_FILL.green },
    { key: 'more', label: 'More', from: 1.3, to: 1.5, share: 0.17, color: LEVEL_FILL.yellow },
    { key: 'far', label: 'High', from: 1.5, to: 2.2, share: 0.17, color: LEVEL_FILL.red },
];
