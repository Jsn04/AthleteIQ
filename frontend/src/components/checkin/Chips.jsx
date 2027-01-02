import React from 'react';

/** Small on/off choices. `picked` is the list of chosen ones. */
export default function Chips({ options, picked, onToggle, label }) {
    return (
        <div className="flex flex-wrap gap-2" role="group" aria-label={label}>
            {options.map((o) => {
                const on = picked.includes(o);
                return (
                    <button key={o} type="button" aria-pressed={on} onClick={() => onToggle(o)}
                        className={`px-4 py-2 rounded-full t-label font-semibold border transition-colors ${on
                            ? 'bg-accent border-accent text-on'
                            : 'border-soft/40 text-soft hover:border-soft hover:text-ink'}`}>
                        {o}
                    </button>
                );
            })}
        </div>
    );
}
