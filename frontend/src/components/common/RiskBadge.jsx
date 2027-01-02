import React from 'react';

const SAYS = { green: ['Low risk', 'text-go'], yellow: ['Caution', 'text-easy'], red: ['High risk', 'text-rest'] };

/** An athlete's injury risk in two words, with a dot in the same colour. */
export default function RiskBadge({ risk, checkedIn = true }) {
  const [label, tone] = (checkedIn && SAYS[(risk || '').toLowerCase()]) || [checkedIn ? '—' : 'No check-in', 'text-soft'];
  return (
    <span className={`inline-flex items-center gap-2 px-4 py-1 rounded-full border border-line t-label font-semibold whitespace-nowrap ${tone}`}>
      {tone !== 'text-soft' && <i className="w-2 h-2 rounded-full bg-current" aria-hidden="true" />}{label}
    </span>
  );
}
