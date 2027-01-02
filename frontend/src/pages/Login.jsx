import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api';
import { forget } from '../data';
import { checkedInToday } from '../components/checkin/metrics';
import { forgetNewAcademyPassword, newAcademyPassword, noteFirstPassword } from '../components/squad/CoachPassword';
import RisingWords from '../components/motion/RisingWords';
import Reveal from '../components/motion/Reveal';
import DoorPicture from './landing/DoorPicture';
import SportIcon, { SPORTS } from './landing/SportIcon';
import Popup, { Go, Input, Problem } from './landing/Popup';
import logo from '../assets/athleteiq_logo.svg';
import './landing/landing.css';

function Login() {
  const [role, setRole] = useState(null);
  const [password, setPassword] = useState('');
  const [athleteName, setAthleteName] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const navigate = useNavigate();
  const isGym = (localStorage.getItem('academyType') || 'sport') === 'gym';

  useEffect(() => { forget(); }, []); // nothing of the last person stays

  const handleLogin = async (e) => {
    e?.preventDefault();
    setError('');
    const gymMode = (localStorage.getItem('academyType') || 'sport') === 'gym';
    if (role === 'coach') {
      if (busy) return;
      if (!password.trim()) {
        setError('Enter your password.');
        return;
      }
      setBusy(true);
      try {
        const academyId = localStorage.getItem('academyId') || '';
        const { data } = await api.post('/auth/coach-login', { academy_id: academyId, password: password.trim() }, { timeout: 90000 });
        localStorage.setItem('role', 'coach');
        localStorage.setItem('coachId', 'coach_' + (academyId || 'default'));
        if (data.coach_sport) localStorage.setItem('coachSport', data.coach_sport);
        else localStorage.removeItem('coachSport');
        noteFirstPassword(data.first_password);
        forgetNewAcademyPassword();
        navigate(gymMode ? '/gym-dashboard' : '/dashboard');
      } catch (err) {
        const status = err?.response?.status;
        setError(status === 401
          ? "That password isn't right. Ask whoever runs the academy."
          : status === 429
            ? 'Too many tries. Wait a minute and try again.'
            : 'Could not sign you in. Check your connection and try again.');
      } finally {
        setBusy(false);
      }
    } else if (role === 'athlete') {
      if (busy) return;
      if (!password.trim()) {
        setError('Enter your password.');
        return;
      }
      setBusy(true);
      try {
        // Checked on the server, which also knows the passwords athletes
        // chose for themselves.
        const { data } = await api.post('/auth/athlete-login', {
          academy_id: localStorage.getItem('academyId') || '',
          athlete_name: athleteName.trim() || null,
          password: password.trim(),
        }, { timeout: 90000 });
        localStorage.setItem('role', 'athlete');
        localStorage.setItem('athleteName', data.athlete_name);
        localStorage.setItem('athleteSport', data.sport || '');
        if (gymMode) { navigate('/gym-member-dashboard'); return; }
        // The day's first visit starts with the check-in; after that, the
        // dashboard. If we can't tell, the check-in page itself says so.
        const already = await api.get(`/wellness/history/${encodeURIComponent(data.athlete_name)}`, {
          params: { academy_id: localStorage.getItem('academyId') || '' }, timeout: 8000,
        }).then((res) => checkedInToday(res.data?.history)).catch(() => false);
        navigate(already ? '/athlete-dashboard' : '/checkin');
      } catch (err) {
        const status = err?.response?.status;
        setError(status === 401
          ? `That name and password don't match. If your ${gymMode ? 'trainer' : 'coach'} added you, ask them for your first password.`
          : status === 429
            ? 'Too many tries. Wait a minute and try again.'
            : 'Could not sign you in. Check your connection and try again.');
      } finally {
        setBusy(false);
      }
    } else if (role === 'parent') {
      if (!athleteName.trim()) {
        setError("Please enter your child's name.");
        return;
      }
      localStorage.setItem('role', 'parent');
      localStorage.setItem('parentChildName', athleteName.trim());
      navigate('/parent');
    } else {
      setError('Wrong password. Try again.');
    }
  };

  const openRole = (r) => {
    setRole(r);
    setError('');
    setPassword('');
    setAthleteName('');
  };

  const close = () => { setRole(null); setError(''); setPassword(''); setAthleteName(''); };
  const switchAcademy = () => {
    ['role', 'athleteName', 'athleteSport', 'coachSport', 'parentChildName'].forEach((k) => localStorage.removeItem(k));
    navigate('/');
  };
  const academy = localStorage.getItem('academyName') || 'your academy';
  const roles = [
    { key: 'coach', title: isGym ? 'Trainer' : 'Coach', text: isGym ? 'See your members, log their sessions and plan workouts.' : 'Your squad before every session and match day.',
      points: isGym ? ['Who has checked in today', 'Log a session for each member', 'Workout plans'] : ['Who is ready, and who should go easier', 'Injury warnings with the reason', 'Session plans and messages'], go: isGym ? 'Sign in as trainer' : 'Sign in as coach' },
    { key: 'athlete', title: isGym ? 'Member' : 'Athlete', text: isGym ? 'Check in, and see what your trainer logged.' : 'Tell your coach how your body feels today.',
      points: isGym ? ['Daily recovery check-in', 'Your own ready to train score', 'Every session you have done'] : ['30-second check-in', 'Your own ready to train score', 'How you have felt, day by day'], go: isGym ? 'Sign in as member' : 'Sign in as athlete' },
    ...(isGym ? [] : [{ key: 'parent', title: 'Parent', text: 'Follow how training is going for your child.',
      points: ['What their coach told them today', 'The weekly report', 'Things that help at home'], go: 'Find my child' }]),
  ];
  const who = roles.find((r) => r.key === role);
  const first = role === 'coach' && newAcademyPassword();

  return (
    <div className="landing min-h-screen bg-gray-950 text-white flex flex-col">
      <header className="border-b border-white/[0.06]">
        <div className="max-w-[1360px] w-full mx-auto flex items-center justify-between px-4 sm:px-8 h-[72px]">
          <img src={logo} alt="AthleteIQ" className="h-14 w-auto" />
          <button type="button" onClick={switchAcademy} className="px-4 py-2.5 rounded-xl text-sm font-bold text-white border border-white/15 hover:border-white/40 transition">Switch academy</button>
        </div>
      </header>

      <main className="flex-1 max-w-[1360px] w-full mx-auto px-4 sm:px-8 pt-10 sm:pt-14 pb-16">
        <div className="grid lg:grid-cols-[minmax(0,1fr)_auto] gap-x-16 gap-y-8 items-end">
          <div>
            <RisingWords className="display door-title text-gray-100" lines={[['WELCOME', 'TO'], academy.toUpperCase().split(/\s+/)]} />
            <p className="text-gray-300 text-lg sm:text-xl leading-relaxed mt-4 max-w-[52ch]">{isGym ? 'Trainers and members each have their own side. Choose yours to sign in.' : 'Coaches, athletes and parents each have their own side. Choose yours to sign in.'}</p>
          </div>
          {!isGym && <ul className="hidden lg:grid grid-cols-7 gap-x-7 gap-y-6 text-indigo-400/70" aria-hidden="true">
            {SPORTS.slice(0, 14).map(([s], i) => <li key={s}><Reveal index={i % 7} y={14}><SportIcon sport={s} size={40} /></Reveal></li>)}
          </ul>}
        </div>

        <div className={`grid gap-5 mt-10 sm:mt-12 ${isGym ? 'md:grid-cols-2' : 'md:grid-cols-3'}`}>
          {roles.map((r, i) => (
            <Reveal key={r.key} index={i + 1}>
              <button type="button" onClick={() => openRole(r.key)} aria-label={`${r.title}. ${r.go}`} className="group w-full h-full flex flex-col text-left rounded-xl border border-white/10 hover:border-indigo-400 bg-[#0d1322] overflow-hidden transition-colors">
                <span className="block w-full h-40 sm:h-44 px-6 pt-5 sm:pt-6 bg-[#121a2d] border-b border-white/10 overflow-hidden"><DoorPicture role={r.key} /></span>
                <span className="flex-1 flex flex-col p-6">
                  <span className="display text-4xl tracking-wide leading-none text-gray-100">{r.title}</span>
                  <span className="text-gray-300 mt-2 mb-5 sm:mb-0 leading-relaxed">{r.text}</span>
                  <span className="hidden sm:block mt-5 space-y-2.5">{r.points.map((t) => <span key={t} className="flex gap-3 text-gray-400"><svg viewBox="0 0 20 20" width="19" height="19" className="shrink-0 mt-[3px] text-indigo-400" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m4 10.5 4 4 8-9" /></svg>{t}</span>)}</span>
                  <span className="hidden sm:block h-7" />
                  <span className="sm:mt-auto rounded-xl bg-indigo-600 group-hover:bg-indigo-500 py-3.5 text-center font-bold text-white transition-colors">{r.go}</span>
                </span>
              </button>
            </Reveal>
          ))}
        </div>
        <button type="button" onClick={() => navigate('/academy-profile')} className="mt-8 text-gray-400 hover:text-white text-sm font-semibold underline underline-offset-4 transition">Academy details and plan</button>
      </main>

      {who && (
        <Popup title={role === 'parent' ? 'Find your child' : `${who.title} sign in`} onClose={close}
          note={role === 'parent' ? `Use the name ${academy} has for them.` : role === 'athlete' ? 'Use your full name and your own password.' : `The ${isGym ? 'trainer' : 'coach'} password for ${academy}.`}>
          <form onSubmit={handleLogin} className="space-y-4" noValidate>
            {role !== 'coach' && (
              <Input id="login-name" label={role === 'parent' ? "Your child's name" : 'Full name'} type="text" value={athleteName} autoComplete={role === 'parent' ? 'off' : 'name'} placeholder="First and last name"
                onChange={(e) => { setAthleteName(e.target.value); setError(''); }} />
            )}
            {role !== 'parent' && (
              <Input id="login-password" label="Password" type="password" value={password} autoComplete="current-password"
                onChange={(e) => { setPassword(e.target.value); setError(''); }} />
            )}
            {first && (
              <p className="bg-indigo-500/10 border border-indigo-500/30 text-gray-200 text-sm px-4 py-3 rounded-xl leading-relaxed">
                Your academy's first {isGym ? 'trainer' : 'coach'} password is <strong>{first}</strong>. You can choose your own once you're in.
              </p>
            )}
            <Problem>{error}</Problem>
            <Go busy={busy}>{busy ? 'Signing in' : role === 'parent' ? 'See their progress' : 'Sign in'}</Go>
          </form>
          {role === 'athlete' && (
            <button type="button" onClick={() => navigate('/join')} className="w-full mt-3 py-3.5 rounded-xl border border-white/15 hover:border-white/40 text-white font-semibold transition">New here? Create your profile</button>
          )}
        </Popup>
      )}
    </div>
  );
}

export default Login;
