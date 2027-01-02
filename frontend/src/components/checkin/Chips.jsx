import React from 'react';

/** One choice that is on or off. */
export const Chip = ({ label, active, onClick }) => (
    <button type="button" aria-pressed={active} onClick={onClick}
        className={`px-4 py-2 rounded-full t-label font-semibold border transition-colors ${active
            ? 'bg-accent border-accent text-on'
            : 'border-soft/40 text-soft hover:border-soft hover:text-ink'}`}>
        {label}
    </button>
);

/** Small on/off choices. `picked` is the list of chosen ones. */
export default function Chips({ options, picked, onToggle, label }) {
    return (
        <div className="flex flex-wrap gap-2" role="group" aria-label={label}>
            {options.map((o) => <Chip key={o} label={o} active={picked.includes(o)} onClick={() => onToggle(o)} />)}
        </div>
    );
}
