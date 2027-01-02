import React from 'react';

// Every sport an academy can choose, as [name, line drawing, circles].
const BALL = [[12, 12, 9]];
export const SPORTS = [
    ['Cricket', 'M10 13.5 17.3 6.2a2 2 0 0 1 2.8 0 2 2 0 0 1 0 2.8L12.8 16.3zM11.4 14.9 4.5 21.5', [[6, 6.5, 2.6]]],
    ['Football', 'M12 8.2l3.6 2.6-1.4 4.3H9.8l-1.4-4.3zM12 8.2V3M15.6 10.8l4.9-1.6M14.2 15.1l3 4.2M9.8 15.1l-3 4.2M8.4 10.8 3.5 9.2', BALL],
    ['Badminton', 'M7.6 15.2 11 4l9 9-11.2 3.4M9.3 9.8l4.9 4.9', [[6, 18, 2.6]]],
    ['Basketball', 'M12 3v18M3 12h18M5.7 5.6c3.4 3.6 3.4 9.2 0 12.8M18.3 5.6c-3.4 3.6-3.4 9.2 0 12.8', BALL],
    ['Skating', 'M6 3v9.5c0 1 .6 1.5 1.6 1.5H18c1.2 0 2-.8 2-2 0-1.9-2-2.4-3.9-3.3C14.2 7.8 13.2 6.3 13 3zM5 16.8h15.5', [[7.3, 20, 1.6], [12.7, 20, 1.6], [18.1, 20, 1.6]]],
    ['Swimming', 'M3 13.5 9.5 8l5.5 5M2 18.5c2 0 2-1.6 4-1.6s2 1.6 4 1.6 2-1.6 4-1.6 2 1.6 4 1.6 2-1.6 4-1.6', [[18, 8.5, 2.1]]],
    ['Athletics', 'M5 12l3-4 5 .5 2.5 3.5H19M12.5 9l-2 5 4 2.5V22M10 15l-1.5 3.5H4', [[14.2, 3.7, 1.9]]],
    ['Tennis', 'M9.3 14.7 3.5 21M10.5 6.5l7 7.5M9 10.5l9.5-4M13 3.8l6.5 7', [[14.2, 9.2, 6]]],
    ['Gymnastics', 'M7.5 2v8M16.5 2v8', [[7.5, 13.5, 3.5], [16.5, 13.5, 3.5]]],
    ['Volleyball', 'M12 12c-1-3.6-4-6-7.4-6.2M12 12c3.6-1 7-.3 8.9 1.9M12 12c-2.6 2.6-3.4 6-2.2 8.7M12.5 3c2.6 1.8 3.9 4.9 3.7 8.3M4 16c2.2.7 4.7.3 6.6-1', BALL],
    ['Kabaddi', 'M6 8.5 9 14l-4 6.5M9 14l5 1.2 1.8 5.3M7.4 10.8l6.8-1.6M18 4v7M21 4v7', [[6, 5.2, 2.1]]],
    ['Wrestling', 'M7 7.8 9 13.2 6 20.5M9 13.2l3 2.6v4.7M17 7.8l-2 5.4 3 7.3M15 13.2l-3 2.6M7.8 10l8.4 0', [[7, 4.6, 2.1], [17, 4.6, 2.1]]],
    ['Boxing', 'M7 20v-5c-2-1-3-3-3-5.5C4 6 6.5 4 10 4h4c3.5 0 6 2 6 5.5S18 15 16.5 15v5zM7 17.3h9.5M4.3 11c2.2 1.5 5.5 1.5 7.7-.3'],
    ['Cycling', 'M5.5 16 9.5 8.5h6.5l2.5 7.5M9.5 8.5l3.5 7.5H5.5M8 5.8h3M16 8.5l-1-3h2.8', [[5.5, 16, 3.8], [18.5, 16, 3.8]]],
    ['Gym and fitness', 'M7 12h10M4 8.5v7M7 6.5v11M17 6.5v11M20 8.5v7M2 11v2M22 11v2'],
];

export default function SportIcon({ sport, size = 28, className = '', draw = false }) {
    const one = SPORTS.find((s) => s[0] === sport);
    if (!one) return null;
    return (
        <svg viewBox="0 0 24 24" width={size} height={size} fill="none" stroke="currentColor" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" className={className} aria-hidden="true">
            <path d={one[1]} {...(draw && { pathLength: 1, className: 'draw-line' })} />{(one[2] || []).map(([x, y, r]) => <circle key={`${x}${y}`} cx={x} cy={y} r={r} {...(draw && { pathLength: 1, className: 'draw-line' })} />)}
        </svg>
    );
}
