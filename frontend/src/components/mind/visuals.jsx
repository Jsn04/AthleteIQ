import React from 'react';

// ── BOX BREATHING ─────────────────────────────────────────────────────────────
function BoxBreathingVisual({ phaseIndex, secondsLeft, currentPhase, totalPhaseDuration, running }) {
    const SIZE = 180;
    const R = 14;
    const progress = running ? (totalPhaseDuration - secondsLeft) / totalPhaseDuration : 0;
    const sideStart = phaseIndex * SIZE;
    const dotOffset = sideStart + progress * SIZE;
    const perim = SIZE * 4;
    const o = Math.min(dotOffset, perim - 0.1);

    let dx, dy;
    if (o < SIZE) { dx = o; dy = 0; }
    else if (o < SIZE * 2) { dx = SIZE; dy = o - SIZE; }
    else if (o < SIZE * 3) { dx = SIZE - (o - SIZE * 2); dy = SIZE; }
    else { dx = 0; dy = SIZE - (o - SIZE * 3); }

    const color = currentPhase?.color || 'rgb(var(--accent))';
    const labels = ['breathe in', 'hold', 'breathe out', 'hold'];
    const active = phaseIndex % 4;

    return (
        <div className="flex items-center justify-center" style={{ height: '280px' }}>
            <svg width="300" height="280" viewBox="-55 -45 290 270">
                <defs>
                    <filter id="boxGlow">
                        <feGaussianBlur stdDeviation="4" result="blur" />
                        <feMerge><feMergeNode in="blur" /><feMergeNode in="SourceGraphic" /></feMerge>
                    </filter>
                </defs>
                <rect x={0} y={0} width={SIZE} height={SIZE} rx={R}
                    fill="none" stroke="rgb(var(--line))" strokeWidth="2" />
                {[
                    [[0, 0], [SIZE, 0]],
                    [[SIZE, 0], [SIZE, SIZE]],
                    [[SIZE, SIZE], [0, SIZE]],
                    [[0, SIZE], [0, 0]],
                ].map(([[x1, y1], [x2, y2]], i) => (
                    <line key={i} x1={x1} y1={y1} x2={x2} y2={y2}
                        stroke={color}
                        strokeWidth={active === i ? 2.5 : 1}
                        opacity={active === i ? 1 : 0.3}
                        strokeLinecap="round"
                        style={{ transition: 'opacity 0.5s, stroke-width 0.5s' }}
                    />
                ))}
                {[[0, 0], [SIZE, 0], [SIZE, SIZE], [0, SIZE]].map(([cx, cy], i) => (
                    <circle key={i} cx={cx} cy={cy} r="4" fill={color} opacity={0.3} />
                ))}
                {[
                    { text: labels[0], x: SIZE / 2, y: -20, anchor: 'middle' },
                    { text: labels[1], x: SIZE + 22, y: SIZE / 2 + 4, anchor: 'start' },
                    { text: labels[2], x: SIZE / 2, y: SIZE + 24, anchor: 'middle' },
                    { text: labels[3], x: -22, y: SIZE / 2 + 4, anchor: 'end' },
                ].map((l, i) => (
                    <text key={i} x={l.x} y={l.y} textAnchor={l.anchor}
                        fontSize="10" fontWeight={active === i ? '800' : '500'}
                        fill={active === i ? '#e0e7ff' : 'rgb(var(--soft))'}
                        letterSpacing="0.08em"
                        style={{ transition: 'fill 0.4s' }}>
                        {l.text}
                    </text>
                ))}
                <text x={SIZE / 2} y={SIZE / 2 - 6} textAnchor="middle"
                    fontSize="42" fontWeight="900" fill="white">{secondsLeft}</text>
                <text x={SIZE / 2} y={SIZE / 2 + 16} textAnchor="middle"
                    fontSize="9" fontWeight="700" fill={color} letterSpacing="0.18em">SECONDS</text>
                <circle cx={dx} cy={dy} r="8" fill={color} filter="url(#boxGlow)" />
                <circle cx={dx} cy={dy} r="4" fill="white" opacity="0.9" />
            </svg>
        </div>
    );
}

// ── 4-7-8 CIRCLE — no rings ───────────────────────────────────────────────────
function CircleBreathingVisual({ secondsLeft, currentPhase, totalPhaseDuration, running }) {
    // Where this part ends up; the transition takes the whole part to get there.
    const scale = running && !currentPhase?.label?.toLowerCase().includes('exhale') ? 1 : 0.5;
    const color = currentPhase?.color || 'rgb(var(--accent))';

    return (
        <div className="flex items-center justify-center" style={{ height: '280px' }}>
            <div className="relative flex items-center justify-center"
                style={{ width: '240px', height: '240px' }}>
                <div className="absolute rounded-full"
                    style={{
                        width: '200px', height: '200px',
                        background: `radial-gradient(circle at 40% 35%, ${color}40 0%, ${color}10 60%, transparent 80%)`,
                        border: `1.5px solid ${color}50`,
                        transform: `scale(${scale})`,
                        transition: `transform ${totalPhaseDuration * 0.95}s ease-in-out`,
                        boxShadow: `0 0 40px ${color}20, inset 0 0 30px ${color}10`,
                    }} />
                <div className="absolute rounded-full"
                    style={{
                        width: '60px', height: '60px',
                        background: `radial-gradient(circle, ${color}60 0%, transparent 70%)`,
                        transform: `scale(${scale})`,
                        transition: `transform ${totalPhaseDuration * 0.95}s ease-in-out`,
                    }} />
                <div className="relative text-center z-10">
                    <p className="text-6xl font-black text-white leading-none">{secondsLeft}</p>
                    <p className="text-[10px] uppercase tracking-widest mt-1 font-bold" style={{ color }}>sec</p>
                </div>
            </div>
        </div>
    );
}

// ── SIGH — lung bars ──────────────────────────────────────────────────────────
function SighVisual({ phaseIndex, secondsLeft, currentPhase, totalPhaseDuration, running }) {
    const isExhale = currentPhase?.label?.toLowerCase().includes('exhale');
    const isSniff = phaseIndex === 1;
    const color = currentPhase?.color || 'rgb(var(--accent))';
    const leftFill = !running || isExhale ? 4 : isSniff ? 100 : 80;
    const rightFill = leftFill;

    return (
        <div className="flex flex-col items-center justify-center gap-6" style={{ height: '280px' }}>
            <div className="text-center">
                <p className="text-6xl font-black text-white leading-none">{secondsLeft}</p>
                <p className="text-[10px] uppercase tracking-widest mt-1 font-bold" style={{ color }}>sec</p>
            </div>
            <div className="flex gap-5 items-end">
                {[leftFill, rightFill].map((fill, i) => (
                    <div key={i}>
                        <p className="text-[9px] text-center mb-2 font-bold uppercase tracking-widest"
                            style={{ color: 'rgb(var(--soft))' }}>{i === 0 ? 'L' : 'R'}</p>
                        <div className="relative rounded-2xl overflow-hidden"
                            style={{ width: '40px', height: '110px', background: 'rgb(var(--paper))', border: `1px solid ${color}25` }}>
                            <div className="absolute bottom-0 w-full rounded-2xl"
                                style={{
                                    height: `${fill}%`,
                                    background: `linear-gradient(to top, ${color}, ${color}70)`,
                                    transition: `height ${totalPhaseDuration * 0.95}s ease-in-out`,
                                    boxShadow: `0 -4px 20px ${color}50`,
                                }} />
                        </div>
                    </div>
                ))}
            </div>
            <p className="text-xs font-bold uppercase tracking-widest" style={{ color: 'rgb(var(--soft))' }}>
                {isExhale ? 'releasing air' : isSniff ? 'topping up' : 'filling lungs'}
            </p>
        </div>
    );
}

// ── BODY SCAN ─────────────────────────────────────────────────────────────────
function BodyScanVisual({ phaseIndex, secondsLeft, currentPhase }) {
    const color = currentPhase?.color || '#10b981';
    // The first part settles the whole body, the last one holds it.
    const active = phaseIndex - 1;
    const bodyPartLabels = ['Feet', 'Calves', 'Thighs', 'Hips & Core', 'Chest', 'Arms & Hands', 'Neck & Jaw', 'Whole body'];

    return (
        <div className="flex items-center justify-center gap-8" style={{ height: '280px' }}>
            <svg width="100" height="220" viewBox="0 0 90 210">
                <defs>
                    <filter id="scanGlow">
                        <feGaussianBlur stdDeviation="3.5" result="blur" />
                        <feMerge><feMergeNode in="blur" /><feMergeNode in="SourceGraphic" /></feMerge>
                    </filter>
                    <radialGradient id="scanGrad" cx="50%" cy="50%" r="50%">
                        <stop offset="0%" stopColor={color} stopOpacity="0.75" />
                        <stop offset="100%" stopColor={color} stopOpacity="0.2" />
                    </radialGradient>
                </defs>
                {/* Base body */}
                <circle cx="45" cy="15" r="13" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="39" y="27" width="12" height="10" rx="4" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1" />
                <rect x="25" y="36" width="40" height="48" rx="10" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="8" y="38" width="15" height="48" rx="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="67" y="38" width="15" height="48" rx="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="23" y="82" width="44" height="18" rx="8" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="24" y="97" width="18" height="34" rx="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="48" y="97" width="18" height="34" rx="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="24" y="129" width="18" height="38" rx="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <rect x="48" y="129" width="18" height="38" rx="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <ellipse cx="33" cy="171" rx="13" ry="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                <ellipse cx="57" cy="171" rx="13" ry="7" fill="rgb(var(--line))" stroke="rgb(var(--edge))" strokeWidth="1.5" />
                {/* Highlights */}
                {active === 0 && <>
                    <ellipse cx="33" cy="171" rx="13" ry="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                    <ellipse cx="57" cy="171" rx="13" ry="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                    <ellipse cx="45" cy="174" rx="22" ry="10" fill="none" stroke={color} strokeWidth="1" opacity="0.25">
                        <animate attributeName="rx" values="18;26;18" dur="2s" repeatCount="indefinite" />
                        <animate attributeName="opacity" values="0.3;0;0.3" dur="2s" repeatCount="indefinite" />
                    </ellipse>
                </>}
                {active === 1 && <>
                    <rect x="24" y="129" width="18" height="38" rx="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                    <rect x="48" y="129" width="18" height="38" rx="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                </>}
                {active === 2 && <>
                    <rect x="24" y="97" width="18" height="34" rx="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                    <rect x="48" y="97" width="18" height="34" rx="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                </>}
                {active === 3 &&
                    <rect x="23" y="82" width="44" height="18" rx="8" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />}
                {active === 4 &&
                    <rect x="25" y="36" width="40" height="48" rx="10" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />}
                {active === 5 && <>
                    <rect x="8" y="38" width="15" height="48" rx="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                    <rect x="67" y="38" width="15" height="48" rx="7" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                </>}
                {active === 6 && <>
                    <rect x="39" y="27" width="12" height="10" rx="4" fill="url(#scanGrad)" stroke={color} strokeWidth="2" filter="url(#scanGlow)" />
                    <ellipse cx="45" cy="25" rx="11" ry="6" fill="url(#scanGrad)" stroke={color} strokeWidth="1.5" filter="url(#scanGlow)" />
                </>}
                {active === 7 && (
                    <g fill="url(#scanGrad)" stroke={color} strokeWidth="1.5" filter="url(#scanGlow)">
                        <circle cx="45" cy="15" r="13" /><rect x="25" y="36" width="40" height="48" rx="10" /><rect x="8" y="38" width="15" height="48" rx="7" /><rect x="67" y="38" width="15" height="48" rx="7" />
                        <rect x="23" y="82" width="44" height="18" rx="8" /><rect x="24" y="97" width="18" height="34" rx="7" /><rect x="48" y="97" width="18" height="34" rx="7" /><rect x="24" y="129" width="18" height="38" rx="7" /><rect x="48" y="129" width="18" height="38" rx="7" />
                    </g>
                )}
            </svg>

            {/* Right side */}
            <div className="flex flex-col gap-3">
                <div>
                    <p className="text-[10px] font-bold uppercase tracking-widest mb-1 text-gray-400">{active < 0 ? 'First' : active > 7 ? 'Now' : 'Letting go'}</p>
                    <p className="text-lg font-black text-white">{active < 0 ? 'Settle' : bodyPartLabels[active]}</p>
                </div>
                <div>
                    <p className="text-6xl font-black text-white leading-none">{secondsLeft}</p>
                    <p className="text-[9px] uppercase tracking-widest mt-1 font-bold" style={{ color }}>sec</p>
                </div>
            </div>
        </div>
    );
}

// ── VISUALISE ─────────────────────────────────────────────────────────────────
function VisualiseVisual({ phaseIndex, secondsLeft, currentPhase, totalPhaseDuration, running }) {
    const progress = running ? (totalPhaseDuration - secondsLeft) / totalPhaseDuration : 0;
    const color = currentPhase?.color || '#f59e0b';
    const total = 8;

    return (
        <div className="relative flex items-center justify-center" style={{ height: '280px', width: '100%' }}>
            <svg className="absolute" width="220" height="220" viewBox="0 0 220 220">
                <circle cx="110" cy="110" r="90" fill="none" stroke="rgb(var(--line))" strokeWidth="1.5" />
                <circle cx="110" cy="110" r="90" fill="none"
                    stroke={color} strokeWidth="2" opacity="0.6"
                    strokeLinecap="round"
                    strokeDasharray={`${2 * Math.PI * 90}`}
                    strokeDashoffset={`${2 * Math.PI * 90 * (1 - (phaseIndex + progress) / total)}`}
                    transform="rotate(-90 110 110)"
                    style={{ transition: `stroke-dashoffset ${totalPhaseDuration}s linear` }}
                />
                {Array.from({ length: total }).map((_, i) => {
                    const angle = (i / total) * Math.PI * 2 - Math.PI / 2;
                    const mx = 110 + 90 * Math.cos(angle);
                    const my = 110 + 90 * Math.sin(angle);
                    return (
                        <circle key={i} cx={mx} cy={my} r="4"
                            fill={i <= phaseIndex ? color : 'rgb(var(--line))'}
                            stroke={color} strokeWidth="1"
                            opacity={i <= phaseIndex ? 1 : 0.3}
                        />
                    );
                })}
            </svg>
            <div className="relative text-center z-10">
                <p className="text-5xl font-black text-white leading-none">{secondsLeft}</p>
                <p className="text-[10px] uppercase tracking-widest mt-1 font-bold" style={{ color }}>sec</p>
                <p className="text-[10px] uppercase tracking-widest mt-3 font-bold text-gray-400">
                    step {phaseIndex + 1} of {total}
                </p>
            </div>
        </div>
    );
}

const VISUALS = { box: BoxBreathingVisual, 478: CircleBreathingVisual, sigh: SighVisual, bodyscan: BodyScanVisual, visualise: VisualiseVisual };

/** The moving picture that goes with an exercise. */
export default function MindVisual({ id, ...rest }) {
    const Visual = VISUALS[id];
    return Visual ? <Visual {...rest} /> : null;
}
