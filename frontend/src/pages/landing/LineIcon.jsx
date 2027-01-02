import React from 'react';

const PATHS = {
    checkin: 'M13 2 4 14h7l-1 8 9-12h-7z',
    score: 'M4.5 18a9 9 0 1 1 15 0M12 13l4-4.5M12 14.2a1.2 1.2 0 1 0 0-2.4 1.2 1.2 0 0 0 0 2.4z',
    load: 'M3 17l6-6 4 4 8-9M15 6h6v6',
    risk: 'M12 3l8 3v6c0 5-3.4 8-8 9-4.6-1-8-4-8-9V6zM12 8.500v4M12 15.800v.1',
    parents: 'M12 20s-7.5-4.6-7.5-10A4.3 4.3 0 0 1 12 7.2 4.3 4.3 0 0 1 19.5 10c0 5.4-7.5 10-7.5 10z',
    planner: 'M5 5h14v15H5zM5 10h14M9 3v4M15 3v4M9 14h6',
    coach: 'M4 20V5h16v15M4 9h16M8 13h5M8 16h8',
    athlete: 'M14 5.500a1.8 1.8 0 1 0 0-3.6 1.8 1.8 0 0 0 0 3.600zM5 12l3-4 5 .5 2.5 3.500H19M12.5 9l-2 5 4 2.500V22M10 15l-1.5 3.500H4',
    sport: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM3.5 9.500c5 1 12 1 17 0M3.5 14.500c5-1 12-1 17 0M12 3v18',
    gym: 'M3 12h18M6 7.500v9M18 7.500v9M9 9.500v5M15 9.500v5',
};

/** The line icons used in the menus, for the public pages. */
export default function LineIcon({ name, size = 22, className = '' }) {
    return (
        <svg viewBox="0 0 24 24" width={size} height={size} fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" className={className} aria-hidden="true">
            <path d={PATHS[name]} />
        </svg>
    );
}
