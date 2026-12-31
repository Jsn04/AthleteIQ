import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import Title from '../components/motion/Title';
import { readyText } from '../components/common/risk';
import axios from 'axios';
import API_BASE_URL from '../config';
import SessionPlanOutput from '../components/SessionPlanOutput';
import SkatingSession from '../components/skating/SkatingSession';
import SkatingWeek from '../components/skating/SkatingWeek';
import { EXTRAS, LESSONS, outline, screenPicture } from '../components/skating/lessons';
import TopLoader from '../components/common/TopLoader';
import LoadingSkeleton from '../components/common/LoadingSkeleton';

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

// ── Squad Banner ──────────────────────────────────────────────────────────────
function SquadBanner({ summary }) {
  if (!summary) return null;
  return (
    <div className="bg-gray-800 border border-gray-700 rounded-2xl p-4 flex items-center justify-between flex-wrap gap-3 mb-6">
      <div className="flex items-center gap-2">
        <span className="text-gray-400 text-sm">Ready to train, squad average today:</span>
        <span className={`text-lg font-black ${readyText(summary.avgReadiness)}`}>{summary.avgReadiness ?? '–'}/100</span>
      </div>
      <div className="flex gap-2 flex-wrap">
        {summary.restCount > 0 && (
          <span className="bg-red-500/10 border border-red-500/20 text-red-400 px-3 py-1 rounded-lg text-xs font-bold">
            🔴 {summary.restCount} rest
          </span>
        )}
        {summary.modifiedCount > 0 && (
          <span className="bg-yellow-500/10 border border-yellow-500/20 text-yellow-400 px-3 py-1 rounded-lg text-xs font-bold">
            🟡 {summary.modifiedCount} modified
          </span>
        )}
        {summary.pushCount > 0 && (
          <span className="bg-green-500/10 border border-green-500/20 text-green-400 px-3 py-1 rounded-lg text-xs font-bold">
            🟢 {summary.pushCount} push
          </span>
        )}
        {summary.restCount === 0 && summary.modifiedCount === 0 && summary.pushCount === 0 && (
          <span className="bg-green-500/10 border border-green-500/20 text-green-400 px-3 py-1 rounded-lg text-xs font-bold">
            ✅ Full squad cleared
          </span>
        )}
      </div>
    </div>
  );
}

// ── Chip Button ───────────────────────────────────────────────────────────────
function Chip({ label, active, onClick }) {
  return (
    <button
      onClick={onClick}
      className={`px-4 py-2 rounded-xl text-sm font-bold border transition ${active
        ? 'bg-purple-600 border-purple-500 text-white'
        : 'bg-gray-800 border-gray-700 text-gray-400 hover:border-purple-500/50 hover:text-purple-400'
        }`}
    >
      {label}
    </button>
  );
}

// ── Something a session can hold, with its picture ────────────────────────────
function Tile({ label, say, show, colour, active, fixed, onClick }) {
  return (
    <button type="button" onClick={onClick} disabled={fixed} aria-pressed={active}
      className={`text-left rounded-2xl border overflow-hidden transition flex flex-col ${active ? 'bg-gray-900' : 'bg-gray-900/40 border-gray-700 hover:border-gray-500'}`}
      style={active ? { borderColor: colour } : undefined}>
      <img src={screenPicture(show)} alt="" className={`w-full h-32 flex-none object-cover bg-gray-950 transition ${active ? '' : 'opacity-40'}`} style={{ objectPosition: '50% 22%' }} />
      <span className="block w-full p-4">
        <span className="flex justify-between items-center gap-2">
          <span className="font-black text-white">{label}</span>
          <span aria-hidden="true" className="w-5 h-5 rounded-full border-2 grid place-items-center text-[11px] leading-none text-gray-950 font-black" style={{ borderColor: active ? colour : '#4b5563', background: active ? colour : 'transparent' }}>{active ? '✓' : ''}</span>
        </span>
        <span className="block text-gray-400 text-sm mt-1 leading-snug">{say}</span>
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
function DayRow({ title, note, days, onFlip }) {
  return (
    <div>
      <p className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
        {title} {note && <span className="text-gray-400 font-normal normal-case tracking-normal">({note})</span>}
      </p>
      <div className="flex gap-2 flex-wrap">
        {DAYS.map((d, i) => <Chip key={d} label={d} active={days.includes(i)} onClick={() => onFlip(i)} />)}
      </div>
    </div>
  );
}

// ── Main Page ─────────────────────────────────────────────────────────────────
export default function SessionPlannerPage() {
  const navigate = useNavigate();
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
  const [hasSkaters, setHasSkaters] = useState(false);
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
  const [allMembers, setAllMembers] = useState([]);
  const [primaryMember, setPrimaryMember] = useState('');
  const [extraMembers, setExtraMembers] = useState([]);
  const [showExtraPicker, setShowExtraPicker] = useState(false);

  // Data state
  const [squadSummary, setSquadSummary] = useState(null);
  const [loadingSquad, setLoadingSquad] = useState(true);

  // Plan state
  const [plan, setPlan] = useState(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  // ── Load members / squad summary on mount ─────────────────────────────────
  useEffect(() => {
    const loadSquad = async () => {
      try {
        const res = await axios.get(`${API}/athletes`, {
          params: { academy_id: academyId }
        });

        const athletes = coachSport
          ? res.data.filter(a =>
            (a.sport || '').toLowerCase() === coachSport.toLowerCase()
          )
          : res.data;

        setHasSkaters(!isGym && athletes.some(a => (a.sport || '').toLowerCase() === 'skating'));

        if (isGym) {
          setAllMembers(athletes);
          setLoadingSquad(false);
          return;
        }

        // Sport: load insights to compute readiness flags
        const insightResults = await Promise.allSettled(
          athletes.map(a =>
            axios.get(`${API}/ai/insights/${encodeURIComponent(a.name)}`, {
              params: { academy_id: academyId }
            })
          )
        );

        let restCount = 0, modifiedCount = 0, pushCount = 0;
        let totalReadiness = 0, known = 0;

        insightResults.forEach(result => {
          if (result.status === 'fulfilled') {
            const score = result.value.data?.score;
            if (score == null) return; // nothing recent to go on
            known++;
            const risk = result.value.data?.risk ?? 'unknown';
            totalReadiness += score;
            if (score < 45 || risk === 'red') restCount++;
            else if (score < 60 || risk === 'yellow') modifiedCount++;
            else if (score >= 85) pushCount++;
          }
        });

        setSquadSummary({
          total: athletes.length,
          avgReadiness: known ? Math.round(totalReadiness / known) : null,
          restCount,
          modifiedCount,
          pushCount,
        });
      } catch (err) {
        console.error('Failed to load squad summary:', err);
      } finally {
        setLoadingSquad(false);
      }
    };

    loadSquad();
  }, [academyId, coachSport, isGym]);

  // ── Generate plan ─────────────────────────────────────────────────────────
  // The week stays on this device until the coach makes a new one.
  const setWeek = w => {
    keepWeek(w);
    try {
      if (w) localStorage.setItem(weekKey(academyId), JSON.stringify(w));
      else localStorage.removeItem(weekKey(academyId));
    } catch { /* no room: the plan is still on the screen */ }
  };

  const missing = !speed ? (focus ? '' : 'Select a session focus to continue')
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

  const flip = (list, set) => i => set(list.includes(i) ? list.filter(x => x !== i) : [...list, i]);

  const handleGenerate = async () => {
    if (!ready) return;
    if (isGym && !primaryMember) { setError('Select a member to plan for.'); return; }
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
      }) : await axios.post(`${API}/session-planner/generate`, {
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
      });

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

  // ── Loading state (only show skeleton for sport — gym is instant) ─────────
  if (loadingSquad && !isGym) return (
    <div className="min-h-screen bg-gray-900 text-white p-6 md:p-8">
      <TopLoader loading={loadingSquad} />
      <div className="max-w-[1480px] mx-auto">
        <LoadingSkeleton type="session-planner" />
      </div>
    </div>
  );

  return (
    <div className="min-h-screen bg-gray-900 text-white p-6 md:p-8">
      <TopLoader loading={loading || loadingSquad} />
      <div className="page-enter max-w-[1480px] mx-auto">

        {/* Page Header */}
        <div className="flex justify-between items-start mb-8 flex-wrap gap-4">
          <div>
            <div className="flex items-center gap-3 flex-wrap">
              <Title className="text-4xl md:text-5xl font-black tracking-tight">Session Planner</Title>
              {coachSport && (
                <span className="bg-blue-500/10 border border-blue-500/20 text-blue-400 text-xs font-black uppercase tracking-wider px-3 py-1 rounded-full">
                  {coachSport} only
                </span>
              )}
            </div>
            <p className="text-gray-400 mt-2">
              {isGym
                ? `AI-generated 1-to-1 workout plans · ${allMembers.length} members`
                : `Plans for one session or a whole week, for ${squadSummary?.total ?? 0} athletes`}
            </p>
          </div>
          <div className="flex gap-2">
            {isGym && (
              <button onClick={() => navigate('/gym-training-log')}
                className="border border-gray-600 text-gray-400 px-4 py-2 rounded-xl text-sm hover:border-purple-500 hover:text-purple-400 transition">
                📒 Training Log
              </button>
            )}
            <button
              onClick={() => navigate(isGym ? '/gym-dashboard' : '/dashboard')}
              className="border border-gray-600 text-gray-400 px-4 py-2 rounded-xl text-sm hover:border-blue-500 hover:text-blue-400 transition"
            >
              ← Dashboard
            </button>
          </div>
        </div>

        {/* Gym: member picker | Sport: squad banner */}
        {isGym ? (
          <div className="bg-gray-800 border border-gray-700 rounded-2xl p-5 mb-6">
            <label className="block text-xs font-black text-gray-400 uppercase tracking-widest mb-3">
              Who are you training? <span className="text-red-400">*</span>
            </label>
            <select
              value={primaryMember}
              onChange={e => setPrimaryMember(e.target.value)}
              className="w-full bg-gray-900 border border-gray-600 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-purple-500 transition text-sm"
            >
              <option value="">— Select a member —</option>
              {allMembers.map(m => (
                <option key={m.id} value={m.name}>{m.name}</option>
              ))}
            </select>

            {/* Optional extra members */}
            {primaryMember && (
              <div className="mt-3">
                {extraMembers.map((em, i) => (
                  <div key={i} className="flex items-center gap-2 mb-2">
                    <select
                      value={em}
                      onChange={e => {
                        const updated = [...extraMembers];
                        updated[i] = e.target.value;
                        setExtraMembers(updated);
                      }}
                      className="flex-1 bg-gray-900 border border-gray-700 rounded-xl px-4 py-2.5 text-white focus:outline-none focus:border-purple-500 transition text-sm"
                    >
                      <option value="">— Select member —</option>
                      {allMembers.filter(m => m.name !== primaryMember && !extraMembers.includes(m.name)).map(m => (
                        <option key={m.id} value={m.name}>{m.name}</option>
                      ))}
                    </select>
                    <button onClick={() => setExtraMembers(prev => prev.filter((_, j) => j !== i))}
                      className="text-gray-500 hover:text-red-400 text-sm px-2">✕</button>
                  </div>
                ))}
                {extraMembers.length < 3 && (
                  <button onClick={() => setExtraMembers(prev => [...prev, ''])}
                    className="text-xs font-bold text-purple-400 hover:text-purple-300 border border-purple-500/30 px-3 py-1.5 rounded-lg transition mt-1">
                    + Add another member
                  </button>
                )}
              </div>
            )}
          </div>
        ) : (
          <SquadBanner summary={squadSummary} />
        )}

        {/* Plan Output — shown after generation */}
        {week ? (
          <SkatingWeek week={week} onChange={setWeek} onReset={() => { setWeek(null); setError(''); }} />
        ) : plan && plan.kind ? (
          <SkatingSession plan={plan} onChange={setPlan}>
            <button onClick={() => { setPlan(null); setError(''); }}
              className="border border-gray-600 text-gray-200 px-5 py-3 rounded-xl font-bold hover:border-white transition">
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
          <div className="grid xl:grid-cols-[minmax(0,1fr)_380px] gap-6 xl:gap-8 items-start">
          <div className="bg-gray-800 border border-gray-700 rounded-2xl p-6 md:p-8 flex flex-col gap-8">

            {/* Kind of session, for a squad with skaters */}
            {hasSkaters && (
              <div>
                <p className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                  Kind of session
                </p>
                <div className="flex gap-2 flex-wrap">
                  <Chip label="General session" active={!speed} onClick={() => setSpeed(false)} />
                  <Chip label="Speed skating" active={speed} onClick={() => setSpeed(true)} />
                </div>
                {speed && (
                  <p className="text-gray-400 text-sm mt-3 leading-relaxed">
                    Built from our 49 drills, sprints, long skates and games, with sets and rest for each one.{' '}
                    <a href={LESSONS} target="_blank" rel="noopener noreferrer"
                      className="text-purple-400 font-bold underline underline-offset-2 hover:text-purple-300">
                      See all drills in 3D
                    </a>
                  </p>
                )}
              </div>
            )}

            {speed && (
              <>
                <div>
                  <p className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">Plan for</p>
                  <div className="flex gap-2 flex-wrap">
                    <Chip label="One skating session" active={span === 'session'} onClick={() => setSpan('session')} />
                    <Chip label="Off skates, 30 min" active={span === 'off'} onClick={() => setSpan('off')} />
                    <Chip label="A whole week" active={span === 'week'} onClick={() => setSpan('week')} />
                  </div>
                </div>
                {span !== 'off' && (
                  <div>
                    <p className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">What the training holds</p>
                    <div className="grid sm:grid-cols-2 2xl:grid-cols-4 gap-3">
                      <Tile label="Drills" say="Technique, in every session." show="stride" colour="#818cf8" active fixed />
                      {EXTRAS.map(e => <Tile key={e.value} {...e} active={add.includes(e.value)} onClick={() => flip(add, setAdd)(e.value)} />)}
                    </div>
                    {span === 'week' && <p className="text-gray-400 text-sm mt-3">Sprints and pacing take turns over the week, so there is always a day between two sprint days.</p>}
                  </div>
                )}
                {span !== 'off' && (
                  <div>
                    <p className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                      Drills for <span className="text-gray-400 font-normal normal-case tracking-normal">(one or more)</span>
                    </p>
                    <div className="flex gap-2 flex-wrap">
                      {SKATING_PARTS.map(p => (
                        <Chip key={p.value} label={p.label} active={parts.includes(p.value)} onClick={() => flip(parts, setParts)(p.value)} />
                      ))}
                    </div>
                  </div>
                )}
                {span === 'week' && (
                  <>
                    <DayRow title="Skating days" days={skateDays} onFlip={flip(skateDays, setSkateDays)} />
                    <DayRow title="Off-skate days" note="Two a week, 30 minutes each" days={offDays}
                      // A third day takes the place of the one picked first, so there are never more than two.
                      onFlip={i => setOffDays(on => (on.includes(i) ? on.filter(x => x !== i) : [...on, i].slice(-2)))} />
                    <div>
                      <label htmlFor="race-day" className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">Race this week?</label>
                      <select id="race-day" value={raceDay} onChange={e => setRaceDay(e.target.value)}
                        className="bg-gray-900 border border-gray-600 rounded-xl px-4 py-3 text-white focus:outline-none focus:border-purple-500 transition text-sm">
                        <option value="">No race</option>
                        {DAY_NAMES.map((d, i) => <option key={d} value={i}>{d}</option>)}
                      </select>
                    </div>
                  </>
                )}
              </>
            )}

            {/* Focus */}
            {!speed && <div>
              <label className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                Session Focus <span className="text-red-400">*</span>
              </label>
              <div className="flex gap-2 flex-wrap">
                {(isGym ? GYM_FOCUS_OPTIONS : FOCUS_OPTIONS).map(f => (
                  <Chip key={f} label={f} active={focus === f} onClick={() => setFocus(f)} />
                ))}
              </div>
            </div>}

            {/* Level and duration */}
            <div className="grid md:grid-cols-2 gap-8">
              {speed && (
                <div>
                  <p className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">Level</p>
                  <div className="flex gap-2 flex-wrap">
                    {LEVELS.map(l => (
                      <Chip key={l.value} label={l.label} active={level === l.value} onClick={() => setLevel(l.value)} />
                    ))}
                  </div>
                </div>
              )}
              {!(speed && span === 'off') && <div>
                <label className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                  Duration
                </label>
                <div className="flex gap-2 flex-wrap">
                  {DURATION_OPTIONS.map(d => (
                    <Chip key={d} label={`${d} min`} active={duration === d} onClick={() => setDuration(d)} />
                  ))}
                </div>
              </div>}
            </div>

            {/* Gym: target muscles | Sport: specific area */}
            {isGym ? (
              <div>
                <label className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                  Target Muscle Groups{' '}
                  <span className="text-gray-500 font-normal normal-case tracking-normal">(optional)</span>
                </label>
                <div className="flex gap-2 flex-wrap">
                  {MUSCLE_OPTIONS.map(mg => (
                    <button key={mg} type="button"
                      onClick={() => setTargetMuscles(prev =>
                        prev.includes(mg) ? prev.filter(x => x !== mg) : [...prev, mg]
                      )}
                      className={`px-4 py-2 rounded-xl text-sm font-bold border transition ${targetMuscles.includes(mg)
                        ? 'bg-purple-600 border-purple-500 text-white'
                        : 'bg-gray-800 border-gray-700 text-gray-400 hover:border-purple-500/50 hover:text-purple-400'}`}>
                      {mg}
                    </button>
                  ))}
                </div>
              </div>
            ) : !speed && (
              <div>
                <label className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                  Anything specific to work on?{' '}
                  <span className="text-gray-500 font-normal normal-case tracking-normal">(optional)</span>
                </label>
                <input type="text" value={specificArea} onChange={e => setSpecificArea(e.target.value)}
                  placeholder="e.g. backhand clears, set pieces, net play, finishing..."
                  className="w-full bg-gray-900 border border-gray-600 rounded-xl px-4 py-3 text-white placeholder-gray-500 focus:outline-none focus:border-purple-500 transition text-sm"
                />
              </div>
            )}

            {/* Match Proximity — sport only */}
            {!isGym && !(speed && span === 'week') && (
              <div>
                <label className="block text-sm font-black text-gray-300 uppercase tracking-widest mb-3">
                  {speed ? 'Race coming up?' : 'Match coming up?'}
                </label>
                <div className="flex gap-2 flex-wrap">
                  {MATCH_OPTIONS.map(m => (
                    <Chip key={m.value} label={speed ? m.label.replace('match', 'race').replace('Match', 'Race') : m.label} active={matchProximity === m.value} onClick={() => setMatchProximity(m.value)} />
                  ))}
                </div>
              </div>
            )}

          </div>

          {/* What it will be, always in sight */}
          <aside className="bg-gray-800 border border-gray-700 rounded-2xl p-6 xl:sticky xl:top-6 flex flex-col gap-5">
            <div>
              <h2 className="text-xl font-black">{speed && span === 'week' ? 'Every skating day' : 'Your session'}</h2>
              <p className="text-gray-400 mt-1">{summary}</p>
            </div>
            {speed && (
              <ol className="flex flex-col">
                {outline({ span, duration, add: raceSoon ? [] : add }).map(([name, min, colour]) => (
                  <li key={name} className="flex gap-3.5">
                    <span aria-hidden="true" className="w-1.5 rounded-full flex-none my-0.5 transition-all duration-500" style={{ background: colour, height: 24 + min * 1.6 }} />
                    <span className="flex-1 flex justify-between gap-3 text-gray-200"><span className="font-bold">{name}</span><span className="text-gray-400 whitespace-nowrap">{min === 5 ? '' : 'about '}{min} min</span></span>
                  </li>
                ))}
              </ol>
            )}
            {speed && span === 'week' && <p className="text-gray-300">{skateDays.length} skating {skateDays.length === 1 ? 'day' : 'days'} and 2 half hours off skates{add.includes('sprint') && add.includes('pace') ? '. Each day has sprints or pacing, not both.' : '.'}</p>}
            {/* Error */}
            {error && (
              <div className="bg-red-500/10 border border-red-500/20 rounded-xl px-4 py-3">
                <p className="text-red-400 text-sm font-bold">⚠️ {error}</p>
              </div>
            )}

            {/* Generate Button */}
            <button
              onClick={handleGenerate}
              disabled={!ready || loading}
              className="w-full bg-purple-600 hover:bg-purple-500 disabled:bg-gray-700 disabled:text-gray-500 disabled:cursor-not-allowed text-white py-4 rounded-xl font-black text-base transition"
            >
              {loading
                ? '⏳ Building your session plan...'
                : speed ? (span === 'week' ? 'Build the week' : 'Build the session') : '✨ Generate Session Plan'}
            </button>

            {!ready && (
              <p className="text-gray-400 text-sm text-center -mt-2">
                {missing}
              </p>
            )}
          </aside>
          </div>
        )}

      </div>
    </div>
  );
}