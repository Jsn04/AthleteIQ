import React, { useState, useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api';
import { forget } from '../data';
import { checkedInToday } from '../components/checkin/metrics';
import { forgetNewAcademyPassword, newAcademyPassword, noteFirstPassword } from '../components/squad/CoachPassword';
import RisingWords from '../components/motion/RisingWords';
import DoorPicture from './landing/DoorPicture';
import SportIcon, { SPORTS } from './landing/SportIcon';
import { Go, Input, Problem } from './landing/Form';
import logo from '../assets/athleteiq_logo.svg';
import './landing/landing.css';

const Tick = () => <svg viewBox="0 0 20 20" width="19" height="19" className="shrink-0 mt-[3px] text-indigo-400" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m4 10.5 4 4 8-9" /></svg>;

function Login() {
  const [role, setRole] = useState(null);
  const [near, setNear] = useState(null);
  const doors = useRef(null);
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
    // The cursor goes to the first box as the door opens.
    setTimeout(() => {
      const door = doors.current?.querySelector(`[data-door="${r}"]`);
      door?.querySelector('input')?.focus({ preventScroll: true });
      if (window.innerWidth < 768) door?.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }, 80);
  };

  const close = () => { setRole(null); setError(''); setPassword(''); setAthleteName(''); };
  const switchAcademy = () => {
    ['role', 'athleteName', 'athleteSport', 'coachSport', 'parentChildName'].forEach((k) => localStorage.removeItem(k));
    navigate('/');
  };
  useEffect(() => {
    if (!role) return undefined;
    const key = (e) => { if (e.key === 'Escape') { setRole(null); doors.current?.querySelector(`[data-door="${role}"] button`)?.focus(); } };
    document.addEventListener('keydown', key);
    return () => document.removeEventListener('keydown', key);
  }, [role]);
  /** The sports near the pointer light up. */
  const glow = (e) => {
    doors.current?.parentElement.querySelectorAll('[data-sport]').forEach((el) => {
      const r = el.getBoundingClientRect();
      const d = Math.hypot(e.clientX - r.left - r.width / 2, e.clientY - r.top - r.height / 2);
      el.style.opacity = String(Math.max(0.45, 1 - d / 260));
      el.style.transform = `scale(${1 + Math.max(0, 1 - d / 150) * 0.28})`;
    });
  };
  const hour = new Date().getHours();
  const greeting = hour < 12 ? 'MORNING,' : hour < 17 ? 'AFTERNOON,' : 'EVENING,';
  const academy = localStorage.getItem('academyName') || 'your academy';
  const roles = [
    { key: 'coach', title: isGym ? 'Trainer' : 'Coach', text: isGym ? 'See your members, log their sessions and plan workouts.' : 'Your squad before every session and match day.',
      points: isGym ? ['Who has checked in today', 'Log a session for each member', 'Workout plans'] : ['Who is ready, and who should go easier', 'Injury warnings with the reason', 'Session plans and messages'], go: isGym ? 'Sign in as trainer' : 'Sign in as coach' },
    { key: 'athlete', title: isGym ? 'Member' : 'Athlete', text: isGym ? 'Check in, and see what your trainer logged.' : 'Tell your coach how your body feels today.',
      points: isGym ? ['Daily recovery check-in', 'Your own ready to train score', 'Every session you have done'] : ['30-second check-in', 'Your own ready to train score', 'How you have felt, day by day'], go: isGym ? 'Sign in as member' : 'Sign in as athlete' },
    ...(isGym ? [] : [{ key: 'parent', title: 'Parent', text: 'Follow how training is going for your child.',
      points: ['What their coach told them today', 'The weekly report', 'Things that help at home'], go: 'Find my child' }]),
  ];
  const first = role === 'coach' && newAcademyPassword();

  return (
    <div className="landing min-h-screen bg-gray-950 text-white flex flex-col">
      <header className="border-b border-white/[0.06]">
        <div className="max-w-[1360px] w-full mx-auto flex items-center justify-between px-4 sm:px-8 h-[72px]">
          <img src={logo} alt="AthleteIQ" className="h-14 w-auto" />
          <button type="button" onClick={switchAcademy} className="px-4 py-2.5 rounded-xl text-sm font-bold text-white border border-white/15 hover:border-white/40 transition">Switch academy</button>
        </div>
      </header>

      <main onPointerMove={isGym ? undefined : glow} className="flex-1 max-w-[1360px] w-full mx-auto px-4 sm:px-8 pt-8 sm:pt-10 pb-14">
        <div className="grid lg:grid-cols-[minmax(0,1fr)_auto] gap-x-16 gap-y-8 items-end">
          <div>
            <RisingWords className="display door-title text-gray-100" lines={[['GOOD', greeting], academy.toUpperCase().split(/\s+/)]} />
            <p className="text-gray-300 text-lg sm:text-xl leading-relaxed mt-4 max-w-[52ch]">{isGym ? 'Trainers and members each have their own side. Choose yours to sign in.' : 'Coaches, athletes and parents each have their own side. Choose yours to sign in.'}</p>
          </div>
          {!isGym && <ul className="hidden lg:grid grid-cols-7 gap-x-7 gap-y-6 text-indigo-300" aria-hidden="true">
            {SPORTS.slice(0, 14).map(([s], i) => <li key={s} data-sport={s} style={{ opacity: 0.6, transition: 'opacity .25s, transform .35s cubic-bezier(.16,1,.3,1)' }}><SportIcon draw sport={s} size={40} /></li>)}
          </ul>}
        </div>

        <div ref={doors} className="flex flex-col md:flex-row gap-4 mt-8 sm:mt-9 md:min-h-[486px]">
          {roles.map((r, i) => {
            const open = role === r.key;
            const shut = role && !open;
            return (
              <div key={r.key} data-door={r.key} onPointerEnter={(e) => e.pointerType === 'mouse' && setNear(r.key)} onPointerLeave={() => setNear(null)}
                className={`door group relative min-w-0 rounded-xl border overflow-hidden bg-[#0d1322] scroll-mt-4 ${open ? 'border-indigo-400' : 'border-white/10 hover:border-white/35'}`}
                style={{ flexGrow: open ? 2.6 : shut ? 0.62 : 1, animationDelay: `${i * 90}ms` }}>
                {open ? (
                  <div className="door-form grid lg:grid-cols-[minmax(0,1fr)_minmax(0,1.15fr)] h-full">
                    <div className="hidden lg:flex flex-col bg-[#121a2d] border-r border-white/10 p-7">
                      <div className="h-44"><DoorPicture role={r.key} lively /></div>
                      <ul className="mt-auto pt-8 space-y-2.5">{r.points.map((t) => <li key={t} className="flex gap-3 text-gray-300"><Tick />{t}</li>)}</ul>
                    </div>
                    <div className="p-6 sm:p-8 flex flex-col justify-center">
                      <div className="flex items-start justify-between gap-4 mb-6">
                        <div>
                          <h2 className="display text-4xl sm:text-5xl tracking-wide leading-none text-gray-100">{role === 'parent' ? 'Find your child' : `${r.title} sign in`}</h2>
                          <p className="text-gray-400 mt-2">{role === 'parent' ? `Use the name ${academy} has for them.` : role === 'athlete' ? 'Your full name and your own password.' : `The ${isGym ? 'trainer' : 'coach'} password for ${academy}.`}</p>
                        </div>
                        <button type="button" onClick={close} aria-label="Close" className="h-10 w-10 -mr-2 -mt-1 shrink-0 flex items-center justify-center rounded-lg text-gray-400 hover:text-white hover:bg-white/10 transition-colors"><svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><path d="M3 3l10 10M13 3 3 13" /></svg></button>
                      </div>
                      <form onSubmit={handleLogin} className="space-y-4" noValidate>
                        {role !== 'coach' && <Input id="login-name" label={role === 'parent' ? "Your child's name" : 'Full name'} type="text" value={athleteName} autoComplete={role === 'parent' ? 'off' : 'name'} placeholder="First and last name" onChange={(e) => { setAthleteName(e.target.value); setError(''); }} />}
                        {role !== 'parent' && <Input id="login-password" label="Password" type="password" value={password} autoComplete="current-password" onChange={(e) => { setPassword(e.target.value); setError(''); }} />}
                        {first && <p className="bg-indigo-500/10 border border-indigo-500/30 text-gray-200 text-sm px-4 py-3 rounded-xl leading-relaxed">Your academy's first {isGym ? 'trainer' : 'coach'} password is <strong>{first}</strong>. You can choose your own once you're in.</p>}
                        <Problem>{error}</Problem>
                        <Go busy={busy}>{busy ? 'Signing in' : role === 'parent' ? 'See their progress' : 'Sign in'}</Go>
                      </form>
                      {role === 'athlete' && <button type="button" onClick={() => navigate('/join')} className="w-full mt-3 py-3.5 rounded-xl border border-white/15 hover:border-white/40 text-white font-semibold transition-colors">New here? Create your profile</button>}
                    </div>
                  </div>
                ) : (
                  <button type="button" onClick={() => openRole(r.key)} aria-label={`${r.title}. ${r.go}`} className="w-full h-full flex flex-col text-left">
                    <span className={`w-full px-6 bg-[#121a2d] border-b border-white/10 overflow-hidden transition-[height,padding] duration-500 ${shut ? 'hidden md:block h-44 pt-6 opacity-50' : 'block h-40 sm:h-44 pt-5 sm:pt-6'}`}>{!shut && <DoorPicture role={r.key} lively={near === r.key} />}</span>
                    <span className="flex-1 w-full flex flex-col p-6">
                      <span className="display text-4xl tracking-wide leading-none text-gray-100">{r.title}</span>
                      {!shut && <>
                        <span className="text-gray-300 mt-2 mb-5 sm:mb-0 leading-relaxed">{r.text}</span>
                        <span className="hidden sm:block mt-5 mb-7 space-y-2.5">{r.points.map((t) => <span key={t} className="flex gap-3 text-gray-400"><Tick />{t}</span>)}</span>
                      </>}
                      <span className={`rounded-xl py-3.5 text-center font-bold text-white transition-colors ${shut ? 'hidden md:block mt-auto border border-white/15 text-sm' : 'sm:mt-auto bg-indigo-600 group-hover:bg-indigo-500'}`}>{shut ? 'Switch' : r.go}</span>
                    </span>
                  </button>
                )}
              </div>
            );
          })}
        </div>
        <button type="button" onClick={() => navigate('/academy-profile')} className="mt-8 text-gray-400 hover:text-white text-sm font-semibold underline underline-offset-4 transition">Academy details and plan</button>
      </main>

    </div>
  );
}

export default Login;
