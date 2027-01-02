import React from 'react';

const ACCENT = 'rgb(var(--accent))';
const INK = 'rgb(var(--ink))';
const LINE = 'rgb(var(--line))';
const EDGE = 'rgb(var(--edge))';

/** The seconds left of this part. */
const Count = ({ children }) => (
    <div className="relative text-center">
        <p className="t-title tabular-nums">{children}</p>
        <p className="t-label mt-1">seconds</p>
    </div>
);

/** A dot goes round a square, one side for each part. */
function BoxBreathingVisual({ phaseIndex, secondsLeft, totalPhaseDuration }) {
    const S = 180;
    const side = phaseIndex % 4;
    // Where the dot will be a second from now; it takes that second to get there.
    const d = Math.min(1, (totalPhaseDuration - secondsLeft + 1) / totalPhaseDuration) * S;
    const [x, y] = [[d, 0], [S, d], [S - d, S], [0, S - d]][side];
    const sides = [[0, 0, S, 0], [S, 0, S, S], [S, S, 0, S], [0, S, 0, 0]];
    const labels = [['breathe in', S / 2, -20, 'middle'], ['hold', S + 20, S / 2 + 4, 'start'], ['breathe out', S / 2, S + 32, 'middle'], ['hold', -20, S / 2 + 4, 'end']];
    return (
        <div className="relative flex items-center justify-center max-w-full">
            <svg viewBox="-60 -44 300 268" className="w-[420px] max-w-full">
                {sides.map(([x1, y1, x2, y2], i) => (
                    <line key={i} x1={x1} y1={y1} x2={x2} y2={y2} stroke={side === i ? INK : EDGE} strokeWidth={side === i ? 3 : 1.5} strokeLinecap="round" style={{ transition: 'stroke .4s' }} />
                ))}
                {labels.map(([text, lx, ly, anchor], i) => (
                    <text key={i} x={lx} y={ly} textAnchor={anchor} fontSize="12" fontWeight={side === i ? 600 : 400} fill={side === i ? INK : 'rgb(var(--soft))'} style={{ transition: 'fill .4s' }}>{text}</text>
                ))}
                <circle r="10" fill={ACCENT} stroke={INK} strokeWidth="2" style={{ transform: `translate(${x}px, ${y}px)`, transition: 'transform 1s linear' }} />
            </svg>
            <div className="absolute inset-0 flex items-center justify-center"><Count>{secondsLeft}</Count></div>
        </div>
    );
}

/** A circle that fills with the breath in, holds, and empties. */
function CircleBreathingVisual({ secondsLeft, currentPhase, totalPhaseDuration, running }) {
    // Where this part ends up; the transition takes the whole part to get there.
    const scale = running && !currentPhase?.label?.toLowerCase().includes('exhale') ? 1 : 0.5;
    return (
        <div className="relative w-[320px] max-w-full aspect-square flex items-center justify-center">
            <div className="absolute inset-0 rounded-full border border-edge" />
            <div className="absolute inset-0 rounded-full bg-accent" style={{ transform: `scale(${scale})`, transition: `transform ${totalPhaseDuration * 0.95}s ease-in-out` }} />
            <Count>{secondsLeft}</Count>
        </div>
    );
}

/** Two lungs that fill, top up and empty. */
function SighVisual({ phaseIndex, secondsLeft, currentPhase, totalPhaseDuration, running }) {
    const out = currentPhase?.label?.toLowerCase().includes('exhale');
    const sniff = phaseIndex === 1;
    const fill = !running || out ? 4 : sniff ? 100 : 80;
    return (
        <div className="flex flex-col items-center gap-6">
            <Count>{secondsLeft}</Count>
            <div className="flex gap-4" aria-hidden="true">
                {['rounded-l-[48px] rounded-r-2xl', 'rounded-r-[48px] rounded-l-2xl'].map((shape) => (
                    <div key={shape} className={`relative w-20 h-44 overflow-hidden border border-edge ${shape}`}>
                        <div className="absolute inset-0 bg-accent origin-bottom" style={{ transform: `scaleY(${fill / 100})`, transition: `transform ${totalPhaseDuration * 0.95}s ease-in-out` }} />
                    </div>
                ))}
            </div>
            <p className="text-soft t-label">{out ? 'releasing air' : sniff ? 'topping up' : 'filling lungs'}</p>
        </div>
    );
}

const box = (x, y, width, height, rx) => ({ x, y, width, height, rx });
/** The body from the feet up, in the order the voice goes through it. */
const BODY = [
    ['Feet', box(20, 164, 26, 14, 7), box(44, 164, 26, 14, 7)],
    ['Calves', box(24, 129, 18, 38, 7), box(48, 129, 18, 38, 7)],
    ['Thighs', box(24, 97, 18, 34, 7), box(48, 97, 18, 34, 7)],
    ['Hips & Core', box(23, 82, 44, 18, 8)],
    ['Chest', box(25, 36, 40, 48, 10)],
    ['Arms & Hands', box(8, 38, 15, 48, 7), box(67, 38, 15, 48, 7)],
    ['Neck & Jaw', box(39, 24, 12, 14, 4), box(32, 2, 26, 26, 13)],
];

function BodyScanVisual({ phaseIndex, secondsLeft }) {
    // The first part settles the whole body, the last one holds it.
    const active = phaseIndex - 1;
    const whole = active >= BODY.length;
    return (
        <div className="flex items-center justify-center gap-12">
            <svg viewBox="4 0 82 182" className="h-[300px]" aria-hidden="true">
                {BODY.map(([name, ...parts], i) => parts.map((p, k) => (
                    <rect key={name + k} {...p} stroke={whole || i === active ? INK : EDGE} strokeWidth="1.5" fill={whole || i === active ? ACCENT : LINE} style={{ transition: 'fill .8s, stroke .8s' }} />
                )))}
            </svg>
            <div className="w-36">
                <p className="t-label text-soft">{active < 0 ? 'First' : 'Letting go'}</p>
                <p className="font-semibold mb-6">{active < 0 ? 'Settle' : whole ? 'Whole body' : BODY[active][0]}</p>
                <p className="t-title tabular-nums">{secondsLeft}</p>
                <p className="t-label mt-1">seconds</p>
            </div>
        </div>
    );
}

/** A ring that closes as the picture in the head goes on. */
function VisualiseVisual({ phaseIndex, secondsLeft, totalPhaseDuration }) {
    const total = 8;
    const R = 140;
    const round = 2 * Math.PI * R;
    const gone = (phaseIndex + Math.min(1, (totalPhaseDuration - secondsLeft + 1) / totalPhaseDuration)) / total;
    return (
        <div className="relative w-[320px] max-w-full aspect-square flex items-center justify-center">
            <svg viewBox="0 0 320 320" className="absolute inset-0" aria-hidden="true">
                <circle cx="160" cy="160" r={R} fill="none" stroke={LINE} strokeWidth="4" />
                <circle cx="160" cy="160" r={R} fill="none" stroke={ACCENT} strokeWidth="6" strokeLinecap="round" strokeDasharray={round} strokeDashoffset={round * (1 - gone)} transform="rotate(-90 160 160)" style={{ transition: 'stroke-dashoffset 1s linear' }} />
                {Array.from({ length: total }, (_, i) => {
                    const a = (i / total) * Math.PI * 2 - Math.PI / 2;
                    return <circle key={i} cx={160 + R * Math.cos(a)} cy={160 + R * Math.sin(a)} r="6" fill={i <= phaseIndex ? INK : EDGE} style={{ transition: 'fill .4s' }} />;
                })}
            </svg>
            <div className="relative text-center">
                <Count>{secondsLeft}</Count>
                <p className="t-label text-soft mt-4">step {phaseIndex + 1} of {total}</p>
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
