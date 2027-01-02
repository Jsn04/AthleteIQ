import React from 'react';

/** Small on/off choices. `picked` is the list of chosen ones. */
export default function Chips({ options, picked, onToggle, label }) {
    return (
        <div className="flex flex-wrap gap-2" role="group" aria-label={label}>
            {options.map((o) => {
                const on = picked.includes(o);
                return (
                    <button key={o} type="button" aria-pressed={on} onClick={() => onToggle(o)}
                        className={`px-3 py-2 rounded-full text-xs font-bold border transition ${on
                            ? 'bg-indigo-600 border-indigo-500 text-white'
                            : 'bg-gray-900/60 border-gray-700 text-gray-300 hover:border-gray-500'}`}>
                        {o}
                    </button>
                );
            })}
        </div>
    );
}
