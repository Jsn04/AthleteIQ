import React, { useState, useEffect, useMemo, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import { athleteHome, isGymAcademy } from '../homeRoutes';
import api from '../api';
import AthleteShell from '../components/common/AthleteShell';
import { requireTrial } from '../utils/trialUtils';
import RatingStep from '../components/checkin/RatingStep';
import Chips from '../components/checkin/Chips';
import CheckInDone from '../components/checkin/CheckInDone';
import { Go, Problem, success } from './landing/Form';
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
  const [sent, setGo] = useState('idle'); // what the send button says: idle, busy, done or failed
  const sending = sent === 'busy' || sent === 'done';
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

  const rate = (key, value) => { setForm((f) => ({ ...f, [key]: value })); setError(''); setGo('idle'); };

  const next = (e) => {
    e.preventDefault();
    if (at === LAST) handleSubmit();
    else if (form[METRICS[at].key] != null) go(seenLast && left === 0 ? LAST : at + 1);
  };

  const handleSubmit = async () => {
    if (left > 0 || sending || !requireTrial()) return;
    setGo('busy');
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
      setGo('failed');
      return;
    }
    await success(setGo);
    setDone(true);
    window.scrollTo(0, 0);
    try {
      const res = await api.get(`/ai/insights/${encodeURIComponent(athleteName)}`, { params: { academy_id: academyId }, timeout: 60000 });
      setInsight(res.data || null);
    } catch {
      setInsight(null);
    }
  };


  const first = athleteName.split(' ')[0];
  if (done) {
    return <AthleteShell current="checkin" bare><CheckInDone name={first} form={form} last={past.todays || past.before[0]} insight={insight} tip={tip} coach={coach} onHome={() => navigate(athleteHome())} /></AthleteShell>;
  }

  const metric = METRICS[at];
  const given = at === LAST || form[metric.key] != null;

  return (
    <AthleteShell current="checkin" bare>
    <div className="px-5 py-6 md:px-12 lg:min-h-screen lg:flex lg:items-center">
      <div className="page-enter w-full max-w-3xl mx-auto">

        <div className="flex items-center gap-4 mb-12">
          <div className="flex gap-1 flex-1" aria-hidden="true">
            {[...METRICS, null].map((m, i) => (
              <span key={m?.key || 'note'} className="h-1 flex-1 rounded-full bg-line overflow-hidden">
                <span className="block h-full rounded-full bg-soft transition-transform duration-500 ease-out origin-left" style={{ transform: `scaleX(${i <= at ? 1 : 0})` }} />
              </span>
            ))}
          </div>
          <span className="text-soft t-label tabular-nums">{at + 1} of {LAST + 1}</span>
        </div>

        {at === 0 && past.todays && (
          <p className="text-soft t-label mb-6 max-w-[36rem]">
            You checked in at {new Date(past.todays.created_at).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' })}. Send another only if something has changed.
          </p>
        )}

        <form onSubmit={next}>
          <div key={at} className={way === 'next' ? 'step-next' : 'step-back'}>
            {at < LAST ? (
              <RatingStep metric={metric} value={form[metric.key]} before={past.before} onRate={rate} titleRef={title}>
                {metric.key === 'soreness' && askWhere && (
                  <div className="drop-in mt-6">
                    <p className="font-semibold mb-4">Where does it hurt?</p>
                    <Chips options={BODY_PARTS} picked={sore} onToggle={(o) => setSore((l) => toggled(l, o))} label="Where does it hurt?" />
                  </div>
                )}
              </RatingStep>
            ) : (
              <>
                <h1 ref={title} tabIndex={-1} style={{ textWrap: 'balance' }} className="t-title outline-none">Anything your {coach} should know?</h1>
                <p className="text-soft mt-2 mb-6">Optional. You can send it as it is.</p>
                <Chips options={gym ? REASONS.filter((r) => r !== 'Competition soon') : REASONS} picked={reasons} onToggle={(o) => setReasons((l) => toggled(l, o))} label="Anything else today?" />
                <textarea value={notes} onChange={(e) => setNotes(e.target.value)} rows="3" maxLength={500} aria-label="Your note"
                  placeholder="Add a note in your own words..." className="field mt-4 py-4 resize-none" />
                <h2 className="font-semibold mt-6">Your answers</h2>
                <div className="sheet grid grid-cols-2 sm:grid-cols-4 gap-x-6 overflow-hidden">
                  {METRICS.map((m, i) => (
                    <div key={m.key} className="relative">
                      <button type="button" onClick={() => go(i)} aria-label={`Change ${m.label.toLowerCase()}, now ${form[m.key]} out of 10`}
                        className="group w-full text-left py-4 hover:text-soft">
                        <span className="block t-sub tabular-nums">{form[m.key]}</span>
                        <span className="block font-semibold t-label mt-1">{m.label}</span>
                        <span className="block text-soft t-label">{wordFor(m, form[m.key])}</span>
                      </button>
                    </div>
                  ))}
                </div>
              </>
            )}
          </div>

          <div className="mt-6"><Problem>{error}</Problem></div>
          <div className="flex gap-4 mt-6">
            {at > 0 && <button type="button" onClick={() => go(at - 1)} disabled={sending} className="btn-line min-h-[56px]">Back</button>}
            {at === LAST
              ? <Go state={sent} busy="Sending..." done="Sent">Send my check-in</Go>
              : <button type="submit" disabled={!given} className="btn flex-1 min-h-[56px] t-body">{seenLast && left === 0 ? 'Done' : 'Next'}</button>}
          </div>
          {at === LAST && <p className="text-soft t-label mt-4">Your {coach}{gym ? '' : ' and parents'} can see your ratings and note.</p>}
        </form>

        {at === 0 && (
          <div className="flex flex-wrap gap-x-6 gap-y-2 mt-6 t-label font-semibold">
            <button type="button" onClick={() => navigate('/vitals')} className="min-h-[44px] text-soft hover:text-ink underline underline-offset-4">
              Vitals Scan{vitals === 'done' && ', done today'}
            </button>
            <button type="button" onClick={() => navigate('/meditation')} className="min-h-[44px] text-soft hover:text-ink underline underline-offset-4">Meditate</button>
          </div>
        )}
      </div>
    </div>
    </AthleteShell>
  );
}

export default AthleteCheckIn;
