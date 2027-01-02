import React from 'react';

// Signals pulled from what the athlete wrote in their check-in note.
// Coach-facing only — athletes are never shown that their words are read,
// or they stop writing honestly.
export default function CheckinSignals({ analysis }) {
  if (!analysis) return null;

  const pills = [];
  if (analysis.injury_flag) {
    pills.push({ key: 'injury', text: `${analysis.injury_detail}`,
      cls: 'text-rest' });
  }
  if (analysis.mental_load_flag) {
    pills.push({ key: 'mental', text: `${analysis.mental_load_detail}`,
      cls: 'text-easy' });
  }
  if (analysis.mismatch) {
    pills.push({ key: 'mismatch', text: `${analysis.mismatch_detail}`,
      cls: 'text-easy' });
  }
  if (analysis.sentiment === 'negative' && !analysis.injury_flag && !analysis.mental_load_flag) {
    pills.push({ key: 'sentiment', text: 'Negative tone',
      cls: 'text-rest' });
  }
  if (analysis.motivation === 'low') {
    pills.push({ key: 'motivation', text: 'Low motivation',
      cls: 'text-soft' });
  }

  if (pills.length === 0) return null;

  return (
    <div className="rounded-xl p-4 mb-4 border border-line">
      <p className="t-label text-soft mb-2">
        From their note
      </p>
      <div className="flex flex-wrap gap-2">
        {pills.map(p => (
          <span key={p.key} className={`t-label font-semibold px-2 py-1 rounded-lg border border-line ${p.cls}`}>
            {p.text}
          </span>
        ))}
      </div>
      {analysis.summary && (
        <p className="text-soft t-label mt-2">{analysis.summary}</p>
      )}
    </div>
  );
}
