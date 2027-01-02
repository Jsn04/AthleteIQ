import React, { useState } from 'react';
import Figure from '../motion/Figure';

const StatCard = ({ label, value, color, sub, icon, subtitle, info }) => {
  const [showInfo, setShowInfo] = useState(false);

  return (
    <div className="rounded-2xl p-6 border border-line relative">
      <div className="flex flex-col gap-1">
        <div className="flex items-center justify-between mb-1">
          <div className="flex items-center gap-2">
            <p className="text-soft t-label">{label}</p>
            {info && (
              <button
                type="button" aria-label={`About ${label}`} aria-expanded={showInfo}
                onClick={() => setShowInfo(!showInfo)}
                className="w-6 h-6 rounded-full border border-line hover:border-soft text-soft hover:text-ink t-label flex items-center justify-center"
              >
                i
              </button>
            )}
          </div>
          {icon && <span className="text-lg opacity-40">{icon}</span>}
        </div>
        <p className={`t-title ${color}`}><Figure value={value} /></p>
        {sub && <p className="text-soft t-label mt-1">{sub}</p>}
        {subtitle && <p className={`${color} t-label mt-1`}>{subtitle}</p>}
      </div>
      {showInfo && (
        <div className="drop-in absolute top-full left-0 right-0 mt-2 z-20 bg-paper border border-soft rounded-xl p-4">
          <p className="text-soft t-label">{info}</p>
        </div>
      )}
    </div>
  );
};

export default StatCard;
