import React, { useState, useEffect, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import { athleteHome, isGymAcademy } from '../homeRoutes';
import api from '../api';
import { requireTrial } from '../utils/trialUtils';
import RatingCard from '../components/checkin/RatingCard';
import Chips from '../components/checkin/Chips';
import CheckInDone from '../components/checkin/CheckInDone';
import { METRICS, BODY_PARTS, REASONS, BASELINE_DAYS, readHistory, usual, compare, advice, TONE } from '../components/checkin/metrics';

const getAcademyId = () => localStorage.getItem('academyId') || '';
const toggled = (list, item) => (list.includes(item) ? list.filter((x) => x !== item) : [...list, item]);

// Injected once — styles the native range input (flat filled track, clean thumb).
// The thumb is large enough for a finger; the track itself stays thin.
const SLIDER_CSS = `
  .aiq-slider {
    -webkit-appearance: none; appearance: none; display: block;
    width: 100%; height: 8px; border-radius: 9999px; cursor: pointer; outline: none;
  }
  .aiq-slider::-webkit-slider-thumb {
    -webkit-appearance: none; appearance: none; width: 24px; height: 24px; border-radius: 50%;
    background: var(--c); border: 3px solid #111827; box-shadow: 0 0 0 2px var(--c); transition: transform .12s ease;
  }
  .aiq-slider::-webkit-slider-thumb:active { transform: scale(1.12); }
  .aiq-slider::-moz-range-thumb {
    width: 20px; height: 20px; border-radius: 50%;
    background: var(--c); border: 3px solid #111827; box-shadow: 0 0 0 2px var(--c);
  }
  .aiq-slider.unrated::-webkit-slider-thumb { background: #6b7280; box-shadow: 0 0 0 2px #6b7280; }
  .aiq-slider.unrated::-moz-range-thumb { background: #6b7280; box-shadow: 0 0 0 2px #6b7280; }
  .aiq-slider:focus-visible { outline: 2px solid #c7d2fe; outline-offset: 8px; }
`;

const Panel = ({ title, children }) => (
  <div className="bg-gray-800 rounded-2xl p-5 border border-gray-700">
    <h2 className="text-white font-black text-sm mb-3">{title}</h2>
    {children}
  </div>
);

function AthleteCheckIn() {
  const navigate = useNavigate();
  const athleteName = (localStorage.getItem('athleteName') || '').trim();
  const athleteSport = localStorage.getItem('athleteSport') || '';
  const academyId = getAcademyId();
  const gym = isGymAcademy();
  const coach = gym ? 'trainer' : 'coach';

  const [form, setForm] = useState({ energy: null, sleep: null, soreness: null, mood: null });
  const [sore, setSore] = useState([]);
  const [reasons, setReasons] = useState([]);
  const [notes, setNotes] = useState('');
  const [history, setHistory] = useState(null); // null until it has loaded
  const [vitals, setVitals] = useState(null);
  const [error, setError] = useState('');
  const [sending, setSending] = useState(false);
  const [done, setDone] = useState(false);
  const [insight, setInsight] = useState(undefined); // undefined while it is worked out

  useEffect(() => {
    if (!athleteName) { navigate('/login'); return; }
    const who = encodeURIComponent(athleteName);
    // Both only add context, so a failure just leaves it out.
    api.get(`/wellness/history/${who}`, { params: { academy_id: academyId, days: 30 } })
      .then((res) => setHistory(res.data?.history || []))
      .catch(() => setHistory(null));
    api.get(`/vitals/today/${who}`, { params: { academy_id: academyId } })
      .then((res) => setVitals(res.data?.submitted ? 'done' : 'open'))
      .catch(() => {});
  }, [athleteName, navigate, academyId]);

  const past = useMemo(() => readHistory(history || []), [history]);
  const rated = METRICS.filter((m) => form[m.key] != null);
  const left = METRICS.length - rated.length;
  const askWhere = form.soreness >= 5;
  const tip = left === 0 ? advice(form, reasons, coach) : '';

  // What stands out against their own usual, for the summary.
  const standouts = rated
    .map((m) => ({ m, c: compare(m, form[m.key], usual(past.before, m.key)) }))
    .filter(({ c }) => c && c.tone !== 'same');

  const rate = (key, value) => { setForm((f) => ({ ...f, [key]: value })); setError(''); };

  const handleSubmit = async () => {
    if (left > 0 || sending || !requireTrial()) return;
    setSending(true);
    setError('');
    // The choices travel inside the note, where the coach and the note
    // analysis already look.
    const note = [
      askWhere && sore.length ? `Sore: ${sore.join(', ')}.` : '',
      reasons.length ? `${reasons.join(', ')}.` : '',
      notes.trim(),
    ].filter(Boolean).join(' ');
    try {
      // The server can take a minute to wake. Giving up early would report a
      // saved check-in as failed and invite a duplicate.
      await api.post('/wellness', { athlete_name: athleteName, ...form, notes: note }, { params: { academy_id: academyId }, timeout: 90000 });
    } catch (err) {
      console.error('Error submitting wellness:', err);
      if (err?.response?.status !== 402) setError("Your check-in didn't send. Your answers are still here, so check your connection and try again.");
      setSending(false);
      return;
    }
    setSending(false);
    setDone(true);
    window.scrollTo(0, 0);
    try {
      const res = await api.get(`/ai/insights/${encodeURIComponent(athleteName)}`, { params: { academy_id: academyId }, timeout: 60000 });
      setInsight(res.data || null);
    } catch {
      setInsight(null);
    }
  };

  const handleLogout = () => {
    localStorage.removeItem('role');
    localStorage.removeItem('athleteName');
    localStorage.removeItem('athleteSport');
    navigate('/login');
  };

  const first = athleteName.split(' ')[0];
  if (done) {
    return <CheckInDone name={first} form={form} last={past.todays || past.before[0]} insight={insight} tip={tip} coach={coach} onHome={() => navigate(athleteHome())} />;
  }

  const baseline = Math.min(past.total, BASELINE_DAYS);
  const navButton = 'border border-gray-700 text-gray-300 px-4 py-2.5 rounded-xl text-xs font-bold transition text-center hover:border-blue-500 hover:text-blue-300';

  return (
    <div className="min-h-screen bg-gray-900 text-white p-4 sm:p-6 md:p-10">
      <style>{SLIDER_CSS}</style>

      <div className="page-enter max-w-6xl mx-auto">

        {/* Header */}
        <div className="mb-6">
          <div className="flex items-start justify-between gap-3">
            <div className="min-w-0">
              <p className="text-blue-400 text-xs font-bold mb-2">
                {new Date().toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long' })}
                {athleteSport && <span className="text-gray-400"> · {athleteSport}</span>}
              </p>
              <h1 className="text-3xl sm:text-4xl font-black tracking-tight leading-tight">
                How are you <span className="text-blue-400">feeling</span>, {first}?
              </h1>
              <p className="text-gray-400 text-sm mt-2 max-w-xl leading-relaxed">
                Four quick ratings. Honest answers help your {coach} set the right session for you.
              </p>
            </div>
            <button onClick={handleLogout}
              className="border border-gray-700 text-gray-400 px-3 py-2 rounded-xl text-xs hover:border-red-500 hover:text-red-400 font-bold transition shrink-0">
              Logout
            </button>
          </div>
          <div className="flex flex-wrap gap-2 mt-5">
            <button onClick={() => navigate(athleteHome())} className={navButton}>Dashboard</button>
            <button onClick={() => navigate('/vitals')} className={navButton}>
              Vitals Scan{vitals === 'done' && <span className="text-emerald-400"> ✓ done today</span>}
            </button>
            <button onClick={() => navigate('/meditation')} className={navButton}>Meditate</button>
          </div>
        </div>

        {past.todays && (
          <p className="bg-amber-500/10 border border-amber-500/30 text-amber-200 rounded-2xl px-4 py-3 mb-4 text-sm">
            You already checked in today at {new Date(past.todays.created_at).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' })}. Send another only if something has changed.
          </p>
        )}

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4 items-start">
          <div className="lg:col-span-2 space-y-4 min-w-0">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 items-start">
              {METRICS.map((m) => (
                <RatingCard key={m.key} metric={m} value={form[m.key]} before={past.before} onRate={rate}>
                  {m.key === 'soreness' && askWhere && (
                    <div className="drop-in mt-4">
                      <p className="text-gray-300 text-xs font-bold mb-2">Where? Tap all that apply</p>
                      <Chips options={BODY_PARTS} picked={sore} onToggle={(o) => setSore((l) => toggled(l, o))} label="Where are you sore?" />
                    </div>
                  )}
                </RatingCard>
              ))}
            </div>

            <div className="bg-gray-800 rounded-2xl p-4 sm:p-5 border border-gray-700">
              <h2 className="text-white font-black text-base">Anything your {coach} should know?</h2>
              <p className="text-gray-400 text-xs mt-1 mb-3">Optional</p>
              <Chips options={gym ? REASONS.filter((r) => r !== 'Competition soon') : REASONS} picked={reasons} onToggle={(o) => setReasons((l) => toggled(l, o))} label="Anything else today?" />
              <textarea value={notes} onChange={(e) => setNotes(e.target.value)} rows="3" maxLength={500} aria-label="Your note"
                placeholder="Add a note in your own words..."
                className="w-full mt-3 bg-gray-900 border border-gray-700 rounded-xl px-4 py-3 text-white placeholder-gray-500 focus:outline-none focus:border-blue-500 transition resize-none text-base sm:text-sm" />
            </div>
          </div>

          <div className="space-y-4 min-w-0">
            <Panel title="Today so far">
              <div className="flex gap-1.5 mb-3" role="img" aria-label={`${rated.length} of 4 rated`}>
                {METRICS.map((m) => (
                  <span key={m.key} className="h-1.5 flex-1 rounded-full transition-colors duration-300" style={{ background: form[m.key] != null ? m.track : '#374151' }} />
                ))}
              </div>
              {left > 0 ? (
                <p className="text-gray-300 text-sm">{rated.length} of 4 rated. Still to go: {METRICS.filter((m) => form[m.key] == null).map((m) => m.label.toLowerCase()).join(', ')}.</p>
              ) : (
                <div className="drop-in">
                  {standouts.length > 0 ? (
                    <ul className="space-y-1.5 mb-3">
                      {standouts.map(({ m, c }) => (
                        <li key={m.key} className="flex justify-between gap-3 text-sm">
                          <span className="text-gray-200 font-bold">{m.label}</span>
                          <span className={`font-bold ${TONE[c.tone]}`}>{c.text}</span>
                        </li>
                      ))}
                    </ul>
                  ) : past.before.length >= 3 && <p className="text-gray-300 text-sm mb-3">All four are close to your usual.</p>}
                  <p className="text-gray-100 text-sm leading-relaxed bg-blue-500/10 border border-blue-500/20 rounded-xl p-3">{tip}</p>
                </div>
              )}
              {error && <p role="alert" className="bg-red-500/10 border border-red-500/30 rounded-xl px-3 py-2.5 mt-3 text-red-300 text-sm font-bold">{error}</p>}
              <button onClick={handleSubmit} disabled={left > 0 || sending}
                className="w-full mt-4 bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700 disabled:text-gray-300 text-white py-3.5 rounded-xl font-black transition flex items-center justify-center gap-2">
                {sending
                  ? <><span className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />Sending...</>
                  : left > 0 ? `Rate ${left} more to send` : 'Send my check-in'}
              </button>
              <p className="text-gray-400 text-xs mt-3 text-center">Your {coach}{gym ? '' : ' and parents'} can see your ratings and note.</p>
            </Panel>

            {history && (
              <Panel title="Your check-ins">
                {past.streak > 0 ? (
                  <div className="flex items-baseline gap-2">
                    <p className="text-3xl font-black text-emerald-400">{past.streak}</p>
                    <p className="text-gray-300 text-sm">{past.streak === 1 ? 'day' : 'days'} in a row{!past.todays ? '. Check in today to keep it going.' : ''}</p>
                  </div>
                ) : <p className="text-gray-300 text-sm">Check in today to start a streak.</p>}
                <div className="mt-4">
                  <div className="flex justify-between text-xs font-bold mb-1.5">
                    <span className="text-gray-300">Personal baseline</span>
                    <span className="text-gray-400">{baseline} of {BASELINE_DAYS}</span>
                  </div>
                  <div className="h-1.5 bg-gray-700 rounded-full overflow-hidden">
                    <div className="bar-grow h-full rounded-full bg-indigo-500" style={{ width: `${(baseline / BASELINE_DAYS) * 100}%` }} />
                  </div>
                  <p className="text-gray-400 text-xs mt-2 leading-relaxed">
                    {baseline >= BASELINE_DAYS
                      ? 'Active. Your score now compares you with your own normal, not an average athlete.'
                      : `After ${BASELINE_DAYS} check-ins your score compares you with your own normal, not an average athlete.`}
                  </p>
                </div>
              </Panel>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

export default AthleteCheckIn;
