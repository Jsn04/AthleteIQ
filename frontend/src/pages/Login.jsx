import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api';
import { forget } from '../data';
import { checkedInToday } from '../components/checkin/metrics';
import { forgetNewAcademyPassword, newAcademyPassword, noteFirstPassword } from '../components/squad/CoachPassword';
import RisingWords from '../components/motion/RisingWords';
import Reveal from '../components/motion/Reveal';
import LineIcon from './landing/LineIcon';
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
    { key: 'coach', icon: isGym ? 'gym' : 'coach', title: isGym ? 'Trainer' : 'Coach', text: isGym ? 'See your members, log their sessions and plan workouts.' : 'See who is ready to train, log sessions and plan the week.' },
    { key: 'athlete', icon: 'athlete', title: isGym ? 'Member' : 'Athlete', text: isGym ? 'Check in, see your recovery and your training log.' : 'Do your 30-second check-in and see how you are doing.' },
    ...(isGym ? [] : [{ key: 'parent', icon: 'parents', title: 'Parent', text: 'Follow your child’s training, recovery and weekly report.' }]),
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

      <main className="flex-1 flex flex-col justify-center max-w-[1360px] w-full mx-auto px-4 sm:px-8 py-10 sm:py-16">
        <RisingWords className="display door-title text-white" lines={[['WELCOME', 'TO'], academy.toUpperCase().split(/\s+/)]} />
        <p className="text-gray-300 text-lg sm:text-xl mt-5 mb-8 sm:mb-10">Who is signing in?</p>
        <div className={`grid gap-4 ${isGym ? 'md:grid-cols-2' : 'md:grid-cols-3'}`}>
          {roles.map((r, i) => (
            <Reveal key={r.key} index={i + 2}>
              <button type="button" onClick={() => openRole(r.key)}
                className="group w-full h-full text-left rounded-2xl border border-white/10 bg-gray-900 hover:border-indigo-400 hover:bg-indigo-500/10 p-5 sm:p-7 flex md:flex-col items-center md:items-start gap-5 md:gap-8 transition">
                <span className="flex h-12 w-12 sm:h-14 sm:w-14 shrink-0 items-center justify-center rounded-xl bg-indigo-500/15 text-indigo-300 group-hover:bg-indigo-600 group-hover:text-white transition"><LineIcon name={r.icon} size={26} /></span>
                <span className="flex-1">
                  <span className="display block text-3xl sm:text-4xl tracking-wide leading-none">{r.title}</span>
                  <span className="block text-gray-400 mt-2 leading-relaxed">{r.text}</span>
                </span>
              </button>
            </Reveal>
          ))}
        </div>
        <button type="button" onClick={() => navigate('/academy-profile')} className="self-start mt-8 text-gray-400 hover:text-white text-sm font-semibold underline underline-offset-4 transition">Academy details and plan</button>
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
