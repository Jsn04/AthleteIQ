import React, { useState, useEffect, useMemo, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import { athleteHome, isGymAcademy } from '../homeRoutes';
import api from '../api';
import { requireTrial } from '../utils/trialUtils';
import RatingStep from '../components/checkin/RatingStep';
import Chips from '../components/checkin/Chips';
import CheckInDone from '../components/checkin/CheckInDone';
import { METRICS, BODY_PARTS, REASONS, readHistory, wordFor, advice } from '../components/checkin/metrics';

const getAcademyId = () => localStorage.getItem('academyId') || '';
const toggled = (list, item) => (list.includes(item) ? list.filter((x) => x !== item) : [...list, item]);

/** The screen after the four ratings: a note, and a last look. */
const LAST = METRICS.length;

function AthleteCheckIn() {
  const navigate = useNavigate();
  const athleteName = (localStorage.getItem('athleteName') || '').trim();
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
  const left = METRICS.filter((m) => form[m.key] == null).length;
  const askWhere = form.soreness >= 5;
  const tip = left === 0 ? advice(form, reasons, coach) : '';

  const [at, setAt] = useState(0);
  const [way, setWay] = useState('next');
  const [seenLast, setSeenLast] = useState(false); // so an edit goes straight back to it
  const title = useRef(null);
  const go = (to) => {
    setWay(to > at ? 'next' : 'back');
    setAt(to);
    if (to === LAST) setSeenLast(true);
    window.scrollTo(0, 0);
  };
  // The new question is announced, and Tab carries on from it.
  const moved = useRef(false);
  useEffect(() => {
    if (moved.current) title.current?.focus({ preventScroll: true });
    moved.current = true;
  }, [at]);

  const rate = (key, value) => { setForm((f) => ({ ...f, [key]: value })); setError(''); };

  const next = (e) => {
    e.preventDefault();
    if (at === LAST) handleSubmit();
    else if (form[METRICS[at].key] != null) go(seenLast && left === 0 ? LAST : at + 1);
  };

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

  const metric = METRICS[at];
  const given = at === LAST || form[metric.key] != null;
  const quiet = 'border border-gray-700 text-gray-400 px-3 py-2 rounded-xl text-xs font-bold transition hover:border-gray-500 hover:text-gray-200';

  return (
    <div className="min-h-screen bg-gray-900 text-white p-4 sm:p-6 md:p-10">
      <div className="page-enter max-w-xl mx-auto">
        <div className="flex items-center justify-between gap-3 mb-6">
          <button type="button" onClick={() => navigate(athleteHome())} className={quiet}>← Dashboard</button>
          <button type="button" onClick={handleLogout} className={quiet}>Logout</button>
        </div>

        <div className="flex items-center gap-3 mb-4">
          <div className="flex gap-1.5 flex-1" aria-hidden="true">
            {[...METRICS, null].map((m, i) => (
              <span key={m?.key || 'note'} className="h-1.5 flex-1 rounded-full bg-gray-700 overflow-hidden">
                <span className="block h-full rounded-full transition-transform duration-500 ease-out origin-left"
                  style={{ background: m?.track || '#6366f1', transform: `scaleX(${i <= at ? 1 : 0})` }} />
              </span>
            ))}
          </div>
          <span className="text-gray-400 text-xs font-bold">{at + 1} of {LAST + 1}</span>
        </div>

        {at === 0 && past.todays && (
          <p className="bg-amber-500/10 border border-amber-500/30 text-amber-200 rounded-2xl px-4 py-3 mb-4 text-sm">
            You checked in at {new Date(past.todays.created_at).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' })}. Send another only if something has changed.
          </p>
        )}

        <form onSubmit={next} className="bg-gray-800 rounded-2xl p-5 sm:p-8 border border-gray-700 overflow-hidden">
          <div key={at} className={way === 'next' ? 'step-next' : 'step-back'}>
            {at < LAST ? (
              <RatingStep metric={metric} value={form[metric.key]} before={past.before} onRate={rate} titleRef={title}>
                {metric.key === 'soreness' && askWhere && (
                  <div className="drop-in mt-6">
                    <p className="text-gray-300 text-sm font-bold mb-2">Where does it hurt?</p>
                    <Chips options={BODY_PARTS} picked={sore} onToggle={(o) => setSore((l) => toggled(l, o))} label="Where does it hurt?" />
                  </div>
                )}
              </RatingStep>
            ) : (
              <>
                <h1 ref={title} tabIndex={-1} className="text-2xl sm:text-3xl font-black tracking-tight leading-tight outline-none">Anything your {coach} should know?</h1>
                <p className="text-gray-400 text-sm mt-2 mb-5">Optional. You can send it as it is.</p>
                <Chips options={gym ? REASONS.filter((r) => r !== 'Competition soon') : REASONS} picked={reasons} onToggle={(o) => setReasons((l) => toggled(l, o))} label="Anything else today?" />
                <textarea value={notes} onChange={(e) => setNotes(e.target.value)} rows="3" maxLength={500} aria-label="Your note"
                  placeholder="Add a note in your own words..."
                  className="w-full mt-3 bg-gray-900 border border-gray-700 rounded-xl px-4 py-3 text-white placeholder-gray-500 focus:outline-none focus:border-blue-500 transition resize-none text-base sm:text-sm" />
                <p className="text-gray-300 text-sm font-bold mt-6 mb-2">Your answers</p>
                <div className="grid grid-cols-2 gap-2">
                  {METRICS.map((m, i) => (
                    <button key={m.key} type="button" onClick={() => go(i)} aria-label={`Change ${m.label.toLowerCase()}, now ${form[m.key]} out of 10`}
                      className="flex items-center gap-3 text-left bg-gray-900/60 border border-gray-700 hover:border-gray-500 rounded-xl px-3 py-2.5 transition">
                      <span className={`text-2xl font-black w-8 text-center shrink-0 ${m.color}`}>{form[m.key]}</span>
                      <span className="min-w-0">
                        <span className="block text-white text-sm font-bold">{m.label}</span>
                        <span className="block text-gray-400 text-xs">{wordFor(m, form[m.key])}</span>
                      </span>
                    </button>
                  ))}
                </div>
              </>
            )}
          </div>

          {error && <p role="alert" className="bg-red-500/10 border border-red-500/30 rounded-xl px-3 py-2.5 mt-5 text-red-300 text-sm font-bold">{error}</p>}
          <div className="flex gap-3 mt-7">
            {at > 0 && (
              <button type="button" onClick={() => go(at - 1)} disabled={sending}
                className="border border-gray-600 text-gray-200 hover:border-gray-400 px-5 py-3.5 rounded-xl font-bold transition disabled:opacity-50">Back</button>
            )}
            <button type="submit" disabled={!given || sending}
              className="flex-1 bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700 disabled:text-gray-400 text-white py-3.5 rounded-xl font-black transition flex items-center justify-center gap-2">
              {sending
                ? <><span className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />Sending...</>
                : at === LAST ? 'Send my check-in' : seenLast && left === 0 ? 'Done' : 'Next'}
            </button>
          </div>
          {at === LAST && <p className="text-gray-400 text-xs mt-3 text-center">Your {coach}{gym ? '' : ' and parents'} can see your ratings and note.</p>}
        </form>

        {at === 0 && (
          <div className="flex flex-wrap items-center justify-center gap-2 mt-5">
            <button type="button" onClick={() => navigate('/vitals')} className={quiet}>
              Vitals Scan{vitals === 'done' && <span className="text-emerald-400"> ✓ done today</span>}
            </button>
            <button type="button" onClick={() => navigate('/meditation')} className={quiet}>Meditate</button>
          </div>
        )}
      </div>
    </div>
  );
}

export default AthleteCheckIn;
