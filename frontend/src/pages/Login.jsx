import React, { useState, useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api';
import { forget } from '../data';
import { enter, leave } from '../passes';
import { FindChild } from './Family';
import { checkedInToday } from '../components/checkin/metrics';
import { forgetNewAcademyPassword, newAcademyPassword, noteFirstPassword } from '../components/squad/CoachPassword';
import RisingWords from '../components/motion/RisingWords';
import DoorPicture from './landing/DoorPicture';
import SportIcon, { SPORTS } from './landing/SportIcon';
import usePress from '../components/motion/usePress';
import { Arrow, Go, Input, Problem, success } from './landing/Form';
import logo from '../assets/athleteiq_logo_short.svg';
import './landing/landing.css';

const Tick = () => <svg viewBox="0 0 20 20" width="19" height="19" className="shrink-0 mt-1 text-soft" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m4 10.5 4 4 8-9" /></svg>;

function Login() {
  const [role, setRole] = useState(null);
  const [near, setNear] = useState(null);
  const doors = useRef(null);
  const [password, setPassword] = useState('');
  const [athleteName, setAthleteName] = useState('');
  const [error, setError] = useState('');
  const [go, setGo] = useState('idle');
  const navigate = useNavigate();
  const isGym = (localStorage.getItem('academyType') || 'sport') === 'gym';

  usePress();
  useEffect(() => { forget(); }, []); // nothing of the last person stays

  const handleLogin = async (e) => {
    e?.preventDefault();
    setError('');
    const gymMode = (localStorage.getItem('academyType') || 'sport') === 'gym';
    if (role === 'coach') {
      if (go === 'busy' || go === 'done') return;
      if (!password.trim()) {
        setError('Enter your password.');
        return;
      }
      setGo('busy');
      try {
        const academyId = localStorage.getItem('academyId') || '';
        const { data } = await api.post('/auth/coach-login', { academy_id: academyId, password: password.trim() }, { timeout: 90000 });
        await success(setGo);
        enter('coach', data.pass, { coachId: 'coach_' + (academyId || 'default'), coachSport: data.coach_sport });
        noteFirstPassword(data.first_password);
        forgetNewAcademyPassword();
        navigate(gymMode ? '/gym-dashboard' : '/dashboard');
      } catch (err) {
        setGo('failed');
        const status = err?.response?.status;
        setError(status === 401
          ? "That password isn't right. Ask whoever runs the academy."
          : status === 429
            ? 'Too many tries. Wait a minute and try again.'
            : 'Could not sign you in. Check your connection and try again.');
      }
    } else if (role === 'athlete') {
      if (go === 'busy' || go === 'done') return;
      if (!password.trim()) {
        setError('Enter your password.');
        return;
      }
      setGo('busy');
      try {
        // Checked on the server, which also knows the passwords athletes
        // chose for themselves.
        const { data } = await api.post('/auth/athlete-login', {
          academy_id: localStorage.getItem('academyId') || '',
          athlete_name: athleteName.trim() || null,
          password: password.trim(),
        }, { timeout: 90000 });
        enter('athlete', data.pass, { athleteName: data.athlete_name, athleteSport: data.sport });
        if (gymMode) { await success(setGo); navigate('/gym-member-dashboard'); return; }
        // The day's first visit starts with the check-in; after that, the
        // dashboard. If we can't tell, the check-in page itself says so.
        const already = await api.get(`/wellness/history/${encodeURIComponent(data.athlete_name)}`, {
          params: { academy_id: localStorage.getItem('academyId') || '' }, timeout: 8000,
        }).then((res) => checkedInToday(res.data?.history)).catch(() => false);
        await success(setGo);
        navigate(already ? '/athlete-dashboard' : '/checkin');
      } catch (err) {
        setGo('failed');
        const status = err?.response?.status;
        setError(status === 401
          ? `That name and password don't match. If your ${gymMode ? 'trainer' : 'coach'} added you, ask them for your first password.`
          : status === 429
            ? 'Too many tries. Wait a minute and try again.'
            : 'Could not sign you in. Check your connection and try again.');
      }
    } else {
      setError('Wrong password. Try again.');
    }
  };

  const openRole = (r) => {
    setRole(r);
    setError('');
    setGo('idle');
    setPassword('');
    setAthleteName('');
    // The cursor goes to the first box as the door opens.
    setTimeout(() => {
      const door = doors.current?.querySelector(`[data-door="${r}"]`);
      door?.querySelector('input')?.focus({ preventScroll: true });
      if (window.innerWidth < 768) door?.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }, 80);
  };

  const close = () => { setRole(null); setError(''); setGo('idle'); setPassword(''); setAthleteName(''); };
  const switchAcademy = () => {
    leave();
    navigate('/', { state: { signIn: true } });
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
    <div className="landing front min-h-screen bg-paper text-ink flex flex-col">
      <header className="border-b border-line">
        <div className="cols h-[72px]"><div className="flex items-center justify-between">
          <img src={logo} alt="AthleteIQ" className="h-12 sm:h-14 w-auto" />
          <button type="button" onClick={switchAcademy} className="py-4 t-label font-semibold text-soft hover:text-ink">Switch academy</button>
        </div></div>
      </header>

      <main onPointerMove={isGym ? undefined : glow} className="cols w-full content-start flex-1 pt-12 pb-12">
          <div className="lg:col-span-8">
            <RisingWords className="t-title" lines={[['GOOD', greeting], academy.toUpperCase().split(/\s+/)]} />
            <p className="text-soft t-body mt-6">{isGym ? 'Trainers and members each have their own side. Choose yours to sign in.' : 'Coaches, athletes and parents each have their own side. Choose yours to sign in.'}</p>
          </div>
          {!isGym && <ul className="hidden lg:grid lg:col-start-9 lg:col-span-4 self-end justify-self-end grid-cols-7 gap-4 text-soft" aria-hidden="true">
            {SPORTS.slice(0, 14).map(([s], i) => <li key={s} data-sport={s} style={{ opacity: 0.6, transition: 'opacity .25s, transform .35s cubic-bezier(.16,1,.3,1)' }}><SportIcon draw sport={s} size={32} /></li>)}
          </ul>}

        <div ref={doors} className="flex flex-col md:flex-row gap-6 mt-12 md:min-h-[486px]">
          {roles.map((r, i) => {
            const open = role === r.key;
            const shut = role && !open;
            return (
              <div key={r.key} data-door={r.key} onPointerEnter={(e) => e.pointerType === 'mouse' && setNear(r.key)} onPointerLeave={() => setNear(null)}
                className={`door group relative min-w-0 rounded-xl border overflow-hidden scroll-mt-4 ${open ? 'border-accent' : 'border-line hover:border-soft'}`}
                style={{ flexGrow: open ? 2.6 : shut ? 0.62 : 1, animationDelay: `${i * 90}ms` }}>
                {open ? (
                  <div className="door-form grid lg:grid-cols-[minmax(0,1fr)_minmax(0,1.15fr)] h-full">
                    <div className="hidden lg:flex flex-col border-r border-line p-6">
                      <div className="h-44"><DoorPicture role={r.key} lively /></div>
                      <ul className="mt-auto pt-6 space-y-2 t-body">{r.points.map((t) => <li key={t} className="flex gap-2 text-soft"><Tick />{t}</li>)}</ul>
                    </div>
                    <div className="p-6 flex flex-col justify-center">
                      <div className="flex items-start justify-between gap-4 mb-6">
                        <div>
                          <h2 className="t-sub">{role === 'parent' ? 'Find your child' : `${r.title} sign in`}</h2>
                          <p className="text-soft t-body mt-2">{role === 'parent' ? 'You need the parent code from the coach.' : role === 'athlete' ? 'Your full name and your own password.' : `The ${isGym ? 'trainer' : 'coach'} password for ${academy}.`}</p>
                        </div>
                        <button type="button" onClick={close} aria-label="Close" className="h-11 w-11 -mr-2 -mt-2 shrink-0 flex items-center justify-center rounded-lg text-soft hover:text-ink"><svg viewBox="0 0 16 16" width="16" height="16" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true"><path d="M3 3l10 10M13 3 3 13" /></svg></button>
                      </div>
                      {role === 'parent' ? <FindChild academyId={localStorage.getItem('academyId') || ''} onIn={() => navigate('/parent')} /> : (
                      <form onSubmit={handleLogin} className="space-y-4" noValidate>
                        {role === 'athlete' && <Input id="login-name" label="Full name" type="text" value={athleteName} autoComplete="name" placeholder="First and last name" onChange={(e) => { setAthleteName(e.target.value); setError(''); setGo('idle'); }} />}
                        <Input id="login-password" label="Password" type="password" value={password} autoComplete="current-password" onChange={(e) => { setPassword(e.target.value); setError(''); setGo('idle'); }} />
                        {first && <p className="border border-line text-soft t-label px-4 py-4 rounded-xl">Your academy's first {isGym ? 'trainer' : 'coach'} password is <strong className="text-ink">{first}</strong>. You can choose your own once you're in.</p>}
                        <Problem>{error}</Problem>
                        <Go state={go} busy="Signing in" done="Signed in">Sign in</Go>
                      </form>
                      )}
                      {role === 'athlete' && <button type="button" onClick={() => navigate('/join')} className="w-full mt-4 py-4 rounded-xl border border-line hover:border-soft t-body font-semibold text-ink">New here? Create your profile</button>}
                    </div>
                  </div>
                ) : (
                  <button type="button" onClick={() => openRole(r.key)} aria-label={`${r.title}. ${r.go}`} className="w-full h-full flex flex-col text-left">
                    <span className={`w-full px-6 border-b border-line overflow-hidden transition-[height,padding] duration-500 ${shut ? 'hidden md:block h-44 pt-6 opacity-50' : 'block h-44 pt-6'}`}>{!shut && <DoorPicture role={r.key} lively={near === r.key} />}</span>
                    <span className="flex-1 w-full flex flex-col p-6">
                      <span className="t-sub">{r.title}</span>
                      {!shut && <>
                        <span className="text-ink t-body mt-2 mb-6 sm:mb-0">{r.text}</span>
                        <span className="hidden sm:block mt-4 mb-6 space-y-2 t-body">{r.points.map((t) => <span key={t} className="flex gap-2 text-soft"><Tick />{t}</span>)}</span>
                      </>}
                      <span className={`door-go rounded-xl border border-soft py-4 items-center justify-center gap-2 font-semibold text-ink ${shut ? 'hidden md:flex mt-auto t-label' : 'flex sm:mt-auto t-body'}`}>{shut ? 'Switch' : <>{r.go}<Arrow /></>}</span>
                    </span>
                  </button>
                )}
              </div>
            );
          })}
        </div>
        <button type="button" onClick={() => navigate('/academy-profile')} className="mt-6 justify-self-start text-soft hover:text-ink t-label font-semibold underline underline-offset-4">Academy details and plan</button>
      </main>

    </div>
  );
}

export default Login;
