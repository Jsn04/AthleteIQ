import React, { useEffect, useMemo, useState } from 'react';
import CoachShell from '../components/common/CoachShell';
import Title from '../components/motion/Title';
import { readyText } from '../components/common/risk';
import { Chip } from '../components/checkin/Chips';
import { Go, Problem } from './landing/Form';
import axios from 'axios';
import { useLive, useSquad } from '../data';
import API_BASE_URL from '../config';
import SessionPlanOutput from '../components/SessionPlanOutput';
import SkatingSession from '../components/skating/SkatingSession';
import SkatingWeek from '../components/skating/SkatingWeek';
import { EXTRAS, LESSONS, outline, screenPicture } from '../components/skating/lessons';
import TopLoader from '../components/common/TopLoader';

const API = API_BASE_URL;
const getAcademyId = () => localStorage.getItem('academyId') || '';
const getCoachId = () =>
  localStorage.getItem('userId') ||
  localStorage.getItem('coachId') ||
  'coach_' + (localStorage.getItem('academyId') || 'default');
const getCoachSport = () => localStorage.getItem('coachSport') || null;
const getAcademyType = () => localStorage.getItem('academyType') || 'sport';

const FOCUS_OPTIONS = ['Fitness', 'Skill', 'Tactical', 'Match Prep', 'Recovery'];
const GYM_FOCUS_OPTIONS = ['Strength', 'Hypertrophy', 'Cardio', 'HIIT', 'Flexibility', 'Recovery'];
const DURATION_OPTIONS = [45, 60, 75, 90];
const MATCH_OPTIONS = [
  { label: 'No match', value: 'no_match' },
  { label: 'Match in 3+ days', value: 'match_3plus' },
  { label: 'Match tomorrow', value: 'match_tomorrow' },
  { label: 'Match today', value: 'match_today' },
];
const SKATING_PARTS = [
  { label: 'Straights', value: 'stride' },
  { label: 'Corners', value: 'corner' },
  { label: 'Starts', value: 'start' },
];
const LEVELS = [
  { label: 'Beginner', value: 'beginner' },
  { label: 'Intermediate', value: 'intermediate' },
  { label: 'Advanced', value: 'advanced' },
];
const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const DAY_NAMES = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const MUSCLE_OPTIONS = ['Chest', 'Back', 'Legs', 'Shoulders', 'Arms', 'Core', 'Full Body'];

/** How the squad is today, in one line. */
function SquadLine({ summary }) {
  if (!summary) return null;
  const counts = [
    summary.restCount > 0 && [`${summary.restCount} rest`, 'text-rest'],
    summary.modifiedCount > 0 && [`${summary.modifiedCount} modified`, 'text-easy'],
    summary.pushCount > 0 && [`${summary.pushCount} push`, 'text-go'],
  ].filter(Boolean);
  return (
    <p className="flex flex-wrap items-baseline gap-x-4 gap-y-1 py-4 mb-6 border-y border-line">
      <span className="text-soft">Ready to train, squad average today</span>
      <span className={`t-sub tabular-nums ${readyText(summary.avgReadiness)}`}>{summary.avgReadiness ?? '–'}/100</span>
      {(counts.length ? counts : [['Full squad cleared', 'text-go']]).map(([text, tone]) => <span key={text} className={`t-label font-semibold ${tone}`}>{text}</span>)}
    </p>
  );
}

/** One question of the form. */
const Ask = ({ title, note, children }) => (
  <div>
    <p className="font-semibold mb-4">{title}{note && <span className="text-soft font-normal t-label"> ({note})</span>}</p>
    {children}
  </div>
);
const Row = ({ children }) => <div className="flex gap-2 flex-wrap">{children}</div>;

// ── Something a session can hold, with its picture ────────────────────────────
function Tile({ label, say, show, active, fixed, onClick }) {
  return (
    <button type="button" onClick={onClick} disabled={fixed} aria-pressed={active}
      className={`text-left rounded-2xl border overflow-hidden flex flex-col ${active ? 'border-accent' : 'border-line hover:border-soft'}`}>
      <img src={screenPicture(show)} alt="" className={`w-full h-32 flex-none object-cover ${active ? '' : 'opacity-40'}`} style={{ objectPosition: '50% 22%' }} />
      <span className="block w-full p-4">
        <span className="flex justify-between items-center gap-2">
          <span className="font-semibold">{label}</span>
          <span aria-hidden="true" className={`w-5 h-5 flex-none rounded-full border grid place-items-center ${active ? 'bg-accent border-accent text-on' : 'border-edge'}`}>
            {active && <svg viewBox="0 0 16 16" width="12" height="12" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round"><path d="M3 8.5l3.5 3.5L13 5" /></svg>}
          </span>
        </span>
        <span className="block text-soft t-label mt-1">{say}</span>
      </span>
    </button>
  );
}

const weekKey = academy => `skatingWeek:${academy}`;
function savedWeek(academy) {
  try {
    const w = JSON.parse(localStorage.getItem(weekKey(academy)));
    return Array.isArray(w?.days) ? w : null;
  } catch {
    return null;
  }
}

// ── Days of the week ──────────────────────────────────────────────────────────
const DayRow = ({ title, note, days, onFlip }) => (
  <Ask title={title} note={note}><Row>{DAYS.map((d, i) => <Chip key={d} label={d} active={days.includes(i)} onClick={() => onFlip(i)} />)}</Row></Ask>
);

// ── Main Page ─────────────────────────────────────────────────────────────────
export default function SessionPlannerPage() {
  const academyId = getAcademyId();
  const coachId = getCoachId();
  const coachSport = getCoachSport();
  const isGym = getAcademyType() === 'gym';

  // Form state
  const [focus, setFocus] = useState('');
  const [duration, setDuration] = useState(60);
  const [specificArea, setSpecificArea] = useState('');
  const [matchProximity, setMatchProximity] = useState('no_match');
  const [targetMuscles, setTargetMuscles] = useState([]);

  // Speed skating: sessions from our own drill library, offered to a squad with skaters
  const [speed, setSpeed] = useState(false);
  const [parts, setParts] = useState(['stride']);
  const [span, setSpan] = useState('session');       // 'session', 'off' or 'week'
  const [skateDays, setSkateDays] = useState([0, 2, 4]);
  const [offDays, setOffDays] = useState([1, 5]);    // always two half hours a week
  const [raceDay, setRaceDay] = useState('');
  const [week, keepWeek] = useState(() => savedWeek(localStorage.getItem('academyId')));
  const [level, setLevel] = useState('beginner');
  const [add, setAdd] = useState(['sprint', 'pace', 'game']);   // what comes next to the drills

  // Gym member picker state
  const [primaryMember, setPrimaryMember] = useState('');
  const [extraMembers, setExtraMembers] = useState([]);
  const [showExtraPicker, setShowExtraPicker] = useState(false);

  // Data state

  // Plan state
  const [plan, setPlan] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  // ── Members / squad ──────────────────────────────────────────────────────
  // The page is there at once. The squad's readiness fills in behind it.
  const squad = useLive('/athletes', { academy_id: academyId });
  const allMembers = useMemo(() => (squad.data || []).filter(a => !coachSport
    || (a.sport || '').toLowerCase() === coachSport.toLowerCase()), [squad.data, coachSport]);
  const loadingSquad = squad.loading;
  const hasSkaters = !isGym && allMembers.some(a => (a.sport || '').toLowerCase() === 'skating');
  const { insights } = useSquad(academyId, isGym ? [] : allMembers.map(a => a.name), { kinds: ['insights'] });
  const squadSummary = useMemo(() => {
    if (isGym || !squad.data) return null;
    const known = allMembers.map(a => insights[a.name]).filter(i => i?.score != null);
    const count = (test) => known.filter(i => test(i.score, i.risk ?? 'unknown')).length;
    const rest = (score, risk) => score < 45 || risk === 'red';
    const easier = (score, risk) => !rest(score, risk) && (score < 60 || risk === 'yellow');
    return {
      total: allMembers.length,
      avgReadiness: known.length ? Math.round(known.reduce((n, i) => n + i.score, 0) / known.length) : null,
      restCount: count(rest),
      modifiedCount: count(easier),
      pushCount: count((score, risk) => !rest(score, risk) && !easier(score, risk) && score >= 85),
    };
  }, [isGym, squad.data, allMembers, insights]);

  // ── Generate plan ─────────────────────────────────────────────────────────
  // The week stays on this device until the coach makes a new one.
  const setWeek = w => {
    keepWeek(w);
    try {
      if (w) localStorage.setItem(weekKey(academyId), JSON.stringify(w));
      else localStorage.removeItem(weekKey(academyId));
    } catch { /* no room: the plan is still on the screen */ }
  };

  const missing = isGym && !primaryMember ? 'Select a member to plan for' : !speed ? (focus ? '' : 'Select a session focus to continue')
    : span === 'off' ? ''
    : !parts.length ? 'Pick straights, corners or starts to continue'
    : span !== 'week' ? ''
    : !skateDays.length ? 'Pick at least one skating day'
    : offDays.length !== 2 ? 'Pick two off-skate days' : '';
  const ready = !missing;
  const raceSoon = span === 'session' && ['match_today', 'match_tomorrow'].includes(matchProximity);
  const summary = speed
    ? `${LEVELS.find(l => l.value === level).label}, ${span === 'off' ? 30 : duration} minutes${raceSoon ? '. Light, because of the race' : ''}`
    : `${focus || 'No focus yet'}, ${duration} minutes`;

  // A new choice is a new try.
  useEffect(() => { setError(''); }, [summary, parts, add, span, matchProximity, primaryMember]);

  const flip = (list, set) => i => set(list.includes(i) ? list.filter(x => x !== i) : [...list, i]);

  const handleGenerate = async () => {
    if (!ready || loading) return;
    setLoading(true);
    setError('');

    const selectedMembers = isGym
      ? [primaryMember, ...extraMembers].filter(Boolean)
      : null;

    try {
      const res = speed && span === 'week' ? await axios.post(`${API}/session-planner/week`, {
        coach_id: coachId,
        academy_id: academyId,
        coach_input: { parts, add, level, duration, skate_days: skateDays, off_days: offDays, race_day: raceDay === '' ? null : Number(raceDay) },
      }, { timeout: 90000 }) : await axios.post(`${API}/session-planner/generate`, {
        coach_id: coachId,
        academy_id: academyId,
        coach_input: speed ? {
          speed_skating: { parts: span === 'off' ? ['off'] : parts, add, level },
          duration,
          match_proximity: matchProximity,
        } : {
          focus,
          duration,
          specific_area: isGym ? (targetMuscles.length > 0 ? targetMuscles.join(', ') : null) : (specificArea || null),
          match_proximity: isGym ? 'no_match' : matchProximity,
          ...(isGym && { academy_type: 'gym', member_names: selectedMembers }),
        }
      }, { timeout: 90000 });

      if (res.data.status === 'rate_limited') {
        setError(res.data.message);
        return;
      }
      if (res.data.status === 'trial_expired') {
        setError('Your 14-day free trial has expired. Contact us to upgrade.');
        return;
      }
      if (res.data.status === 'error') {
        setError(res.data.message || 'Something went wrong. Please try again.');
        return;
      }

      if (res.data.week) setWeek(res.data.week);
      else setPlan(res.data.plan);
    } catch (err) {
      setError('Failed to generate session plan. Please try again.');
      console.error(err);
    } finally {
      setLoading(false);
    }
  };

  return (
    <CoachShell current="planner">
      <TopLoader loading={loading || loadingSquad} />
      <div className="page-enter max-w-[1480px] mx-auto">

        <header className="mb-6">
          <Title>Session planner</Title>
          <p className="text-soft mt-2">
            {isGym
              ? `AI-generated 1-to-1 workout plans, ${allMembers.length} members`
              : `Plans for one session or a whole week, for ${squadSummary?.total ?? 0} athletes`}
            {coachSport && `, ${coachSport} only`}
          </p>
        </header>

        {!isGym && <SquadLine summary={squadSummary} />}

        {/* Plan Output — shown after generation */}
        {week ? (
          <SkatingWeek week={week} onChange={setWeek} onReset={() => { setWeek(null); setError(''); }} />
        ) : plan && plan.kind ? (
          <SkatingSession plan={plan} onChange={setPlan}>
            <button onClick={() => { setPlan(null); setError(''); }}
              className="btn-line">
              New plan
            </button>
          </SkatingSession>
        ) : plan ? (
          <SessionPlanOutput
            plan={plan}
            onReset={() => { setPlan(null); setError(''); }}
            squadSummary={squadSummary}
          />
        ) : (

          /* ── Setup Form ── */
          <div className="grid grid-cols-1 xl:grid-cols-12 gap-x-6 gap-y-12 items-start">
          <div className="xl:col-span-8 xl:pr-6 space-y-12">

            {isGym && (
              <div>
                <label htmlFor="member" className="block font-semibold mb-4">Who are you training?</label>
                <select id="member" value={primaryMember} onChange={e => setPrimaryMember(e.target.value)} className="field sm:max-w-md">
                  <option value="">Select a member</option>
                  {allMembers.map(m => <option key={m.id} value={m.name}>{m.name}</option>)}
                </select>

                {/* Optional extra members */}
                {primaryMember && (
                  <div className="mt-4 space-y-4">
                    {extraMembers.map((em, i) => (
                      <div key={i} className="flex items-center gap-4 sm:max-w-md">
                        <select value={em} aria-label={`Member ${i + 2}`} className="field"
                          onChange={e => setExtraMembers(prev => prev.map((x, j) => (j === i ? e.target.value : x)))}>
                          <option value="">Select member</option>
                          {allMembers.filter(m => m.name !== primaryMember && (m.name === em || !extraMembers.includes(m.name))).map(m => (
                            <option key={m.id} value={m.name}>{m.name}</option>
                          ))}
                        </select>
                        <button type="button" onClick={() => setExtraMembers(prev => prev.filter((_, j) => j !== i))} className="min-h-[44px] t-label font-semibold text-soft hover:text-ink">Remove</button>
                      </div>
                    ))}
                    {extraMembers.length < 3 && (
                      <button type="button" onClick={() => setExtraMembers(prev => [...prev, ''])} className="btn-line">+ Add another member</button>
                    )}
                  </div>
                )}
              </div>
            )}

            {/* Kind of session, for a squad with skaters */}
            {hasSkaters && (
              <Ask title="Kind of session">
                <Row>
                  <Chip label="General session" active={!speed} onClick={() => setSpeed(false)} />
                  <Chip label="Speed skating" active={speed} onClick={() => setSpeed(true)} />
                </Row>
                {speed && (
                  <p className="text-soft mt-4 max-w-[40rem]">
                    Built from our 49 drills, sprints, long skates and games, with sets and rest for each one.{' '}
                    <a href={LESSONS} target="_blank" rel="noopener noreferrer" className="text-ink font-semibold underline underline-offset-4 hover:text-soft">See all drills in 3D</a>
                  </p>
                )}
              </Ask>
            )}

            {speed && (
              <>
                <Ask title="Plan for">
                  <Row>
                    <Chip label="One skating session" active={span === 'session'} onClick={() => setSpan('session')} />
                    <Chip label="Off skates, 30 min" active={span === 'off'} onClick={() => setSpan('off')} />
                    <Chip label="A whole week" active={span === 'week'} onClick={() => setSpan('week')} />
                  </Row>
                </Ask>
                {span !== 'off' && (
                  <Ask title="What the training holds">
                    <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 lg:gap-6">
                      <Tile label="Drills" say="Technique, in every session." show="stride" active fixed />
                      {EXTRAS.map(e => <Tile key={e.value} {...e} active={add.includes(e.value)} onClick={() => flip(add, setAdd)(e.value)} />)}
                    </div>
                    {span === 'week' && <p className="text-soft t-label mt-4 max-w-[40rem]">Sprints and pacing take turns over the week, so there is always a day between two sprint days.</p>}
                  </Ask>
                )}
                {span !== 'off' && (
                  <Ask title="Drills for" note="one or more">
                    <Row>{SKATING_PARTS.map(p => <Chip key={p.value} label={p.label} active={parts.includes(p.value)} onClick={() => flip(parts, setParts)(p.value)} />)}</Row>
                  </Ask>
                )}
                {span === 'week' && (
                  <>
                    <DayRow title="Skating days" days={skateDays} onFlip={flip(skateDays, setSkateDays)} />
                    <DayRow title="Off-skate days" note="Two a week, 30 minutes each" days={offDays}
                      // A third day takes the place of the one picked first, so there are never more than two.
                      onFlip={i => setOffDays(on => (on.includes(i) ? on.filter(x => x !== i) : [...on, i].slice(-2)))} />
                    <div>
                      <label htmlFor="race-day" className="block font-semibold mb-4">Race this week?</label>
                      <select id="race-day" value={raceDay} onChange={e => setRaceDay(e.target.value)} className="field max-w-[16rem]">
                        <option value="">No race</option>
                        {DAY_NAMES.map((d, i) => <option key={d} value={i}>{d}</option>)}
                      </select>
                    </div>
                  </>
                )}
              </>
            )}

            {!speed && (
              <Ask title="Session focus">
                <Row>{(isGym ? GYM_FOCUS_OPTIONS : FOCUS_OPTIONS).map(f => <Chip key={f} label={f} active={focus === f} onClick={() => setFocus(f)} />)}</Row>
              </Ask>
            )}
            {speed && (
              <Ask title="Level">
                <Row>{LEVELS.map(l => <Chip key={l.value} label={l.label} active={level === l.value} onClick={() => setLevel(l.value)} />)}</Row>
              </Ask>
            )}
            {!(speed && span === 'off') && (
              <Ask title="Duration">
                <Row>{DURATION_OPTIONS.map(d => <Chip key={d} label={`${d} min`} active={duration === d} onClick={() => setDuration(d)} />)}</Row>
              </Ask>
            )}

            {/* Gym: target muscles | Sport: specific area */}
            {isGym ? (
              <Ask title="Target muscle groups" note="optional">
                <Row>{MUSCLE_OPTIONS.map(mg => <Chip key={mg} label={mg} active={targetMuscles.includes(mg)} onClick={() => flip(targetMuscles, setTargetMuscles)(mg)} />)}</Row>
              </Ask>
            ) : !speed && (
              <div>
                <label htmlFor="area" className="block font-semibold mb-4">Anything specific to work on? <span className="text-soft font-normal t-label">(optional)</span></label>
                <input id="area" type="text" value={specificArea} onChange={e => setSpecificArea(e.target.value)}
                  placeholder="e.g. backhand clears, set pieces, net play, finishing..." className="field" />
              </div>
            )}

            {/* Match Proximity — sport only */}
            {!isGym && !(speed && span === 'week') && (
              <Ask title={speed ? 'Race coming up?' : 'Match coming up?'}>
                <Row>
                  {MATCH_OPTIONS.map(m => (
                    <Chip key={m.value} label={speed ? m.label.replace('match', 'race').replace('Match', 'Race') : m.label} active={matchProximity === m.value} onClick={() => setMatchProximity(m.value)} />
                  ))}
                </Row>
              </Ask>
            )}
          </div>

          {/* What it will be, always in sight */}
          <aside className="xl:col-span-4 border border-line rounded-2xl p-4 sm:p-6 xl:sticky xl:top-6 space-y-6">
            <div>
              <h2 className="t-sub">{speed && span === 'week' ? 'Every skating day' : 'Your session'}</h2>
              <p className="text-soft mt-1">{summary}</p>
            </div>
            {speed && (
              <ol>
                {outline({ span, duration, add: raceSoon ? [] : add }).map(([name, min, colour]) => (
                  <li key={name} className="flex gap-4">
                    <span aria-hidden="true" className="w-1 rounded-full flex-none my-[2px] transition-all duration-500" style={{ background: colour, height: 24 + min * 1.6 }} />
                    <span className="flex-1 flex justify-between gap-4"><span className="font-semibold">{name}</span><span className="text-soft whitespace-nowrap tabular-nums">{min === 5 ? '' : 'about '}{min} min</span></span>
                  </li>
                ))}
              </ol>
            )}
            {speed && span === 'week' && <p>{skateDays.length} skating {skateDays.length === 1 ? 'day' : 'days'} and 2 half hours off skates{add.includes('sprint') && add.includes('pace') ? '. Each day has sprints or pacing, not both.' : '.'}</p>}
            <Problem>{error}</Problem>
            <form onSubmit={e => { e.preventDefault(); handleGenerate(); }}>
              <Go state={loading ? 'busy' : error ? 'failed' : 'idle'} off={!ready} busy={speed && span === 'week' ? 'Building the week...' : 'Building your session plan...'}>
                {speed ? (span === 'week' ? 'Build the week' : 'Build the session') : 'Generate session plan'}
              </Go>
              {!ready && <p className="text-soft t-label mt-4">{missing}</p>}
            </form>
          </aside>
          </div>
        )}

      </div>
    </CoachShell>
  );
}
