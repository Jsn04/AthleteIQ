import React, { useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api';
import { athleteHome, isGymAcademy } from '../homeRoutes';
import Title from '../components/motion/Title';
import ProfileFields from '../components/profile/ProfileFields';
import { STEPS, draftOf, problems, reason, toBody, words } from '../components/profile/profile';
import logo from '../assets/athleteiq_logo.svg';

/** A new athlete makes their own profile, one page of questions at a time. */
export default function JoinProfile() {
    const navigate = useNavigate();
    const gym = isGymAcademy();
    const academyId = localStorage.getItem('academyId') || '';
    const academy = localStorage.getItem('academyName') || 'Your academy';

    const [draft, setDraft] = useState(() => draftOf({}, gym));
    const [photo, setPhoto] = useState(null);
    const [at, setAt] = useState(0);
    const [tried, setTried] = useState(false); // problems show once they try to go on
    const [error, setError] = useState('');
    const [busy, setBusy] = useState(false);
    const [made, setMade] = useState(null);
    const form = useRef(null);

    const step = STEPS[at];
    const last = at === STEPS.length - 1;
    const errors = tried ? problems(step.key, draft, gym) : {};

    const go = (to) => {
        setAt(to);
        setTried(false);
        setError('');
        window.scrollTo(0, 0);
    };

    const next = async (e) => {
        e.preventDefault();
        if (busy) return;
        if (Object.keys(problems(step.key, draft, gym)).length) {
            setTried(true);
            requestAnimationFrame(() => form.current?.querySelector('[aria-invalid="true"]')?.focus());
            return;
        }
        if (!last) { go(at + 1); return; }
        setBusy(true);
        setError('');
        // The server can take a minute to wake. Giving up early would report
        // a saved profile as failed.
        const options = { params: { academy_id: academyId }, timeout: 90000 };
        try {
            const { data } = await api.post('/athletes/join', toBody(draft, gym, true), options);
            // The profile is what matters. A photo can be added again later.
            if (photo) await api.post(`/athletes/${data.id}/photo`, { image: photo }, options).catch(() => { });
            setMade(data);
            window.scrollTo(0, 0);
        } catch (err) {
            // A 402 already has its own notice.
            if (err?.response?.status !== 402) {
                setError(err?.response?.status === 429
                    ? 'Too many new profiles at once. Wait a few minutes and try again.'
                    : reason(err, "Your profile didn't save. Your answers are still here, so check your connection and try again."));
            }
        } finally { setBusy(false); }
    };

    const enter = () => {
        ['coachSport', 'parentChildName'].forEach((k) => localStorage.removeItem(k));
        localStorage.setItem('role', 'athlete');
        localStorage.setItem('athleteName', made.name);
        localStorage.setItem('athleteSport', made.sport || '');
        navigate(athleteHome(), { replace: true });
    };

    if (made) {
        return (
            <div className="min-h-screen bg-gray-900 text-white flex items-center justify-center p-4 sm:p-10">
                <div className="page-enter w-full max-w-md text-center">
                    <span className="inline-flex w-16 h-16 rounded-full bg-emerald-500/15 border border-emerald-500/40 items-center justify-center mb-5">
                        <svg viewBox="0 0 24 24" width="30" height="30" fill="none" stroke="#34d399" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m5 12.5 4.5 4.5L19 7.5" /></svg>
                    </span>
                    <Title className="text-3xl font-black tracking-tight">{`You're in, ${words(made.name)[0]}`}</Title>
                    <p className="text-gray-400 text-sm leading-relaxed mt-3 mb-8">
                        {academy} can see your profile now. Next time, sign in with your full name and the password you chose.
                    </p>
                    <button type="button" onClick={enter} className="w-full bg-indigo-600 hover:bg-indigo-500 text-white py-3.5 rounded-xl font-black transition">
                        Start training
                    </button>
                </div>
            </div>
        );
    }

    return (
        <div className="min-h-screen bg-gray-900 text-white p-4 sm:p-8">
            <div className="page-enter max-w-xl mx-auto">
                <div className="flex items-center justify-between mb-6">
                    <img src={logo} alt="AthleteIQ" className="h-16 w-auto opacity-80" />
                    <button type="button" onClick={() => navigate('/login')} disabled={busy}
                        className="border border-gray-600 text-gray-400 px-4 py-2 rounded-xl text-sm hover:border-indigo-500 hover:text-indigo-400 transition">
                        Cancel
                    </button>
                </div>

                <div className="flex items-center gap-2 mb-6" role="progressbar" aria-label="Your profile" aria-valuemin={1} aria-valuemax={STEPS.length} aria-valuenow={at + 1}>
                    {STEPS.map((s, i) => (
                        <span key={s.key} className={`h-1.5 flex-1 rounded-full transition-colors duration-500 ${i <= at ? 'bg-indigo-500' : 'bg-gray-700'}`} />
                    ))}
                    <span className="text-gray-400 text-xs font-bold ml-2">{at + 1} of {STEPS.length}</span>
                </div>

                <form ref={form} onSubmit={next} noValidate key={step.key} className="fade-in bg-gray-800 rounded-2xl p-5 sm:p-7 border border-gray-700">
                    <h1 className="text-2xl font-black tracking-tight">{gym && step.key === 'sport' ? 'Your goals' : step.title}</h1>
                    <p className="text-gray-400 text-sm mt-1 mb-6">{gym ? step.text.replace('coach', 'trainer') : step.text}</p>
                    <ProfileFields step={step.key} draft={draft} errors={errors} gym={gym} joining photo={photo} onPhoto={setPhoto}
                        set={(change) => { setDraft((d) => ({ ...d, ...change })); setError(''); }} />
                    {error && <p role="alert" className="bg-rose-500/10 border border-rose-500/30 text-rose-300 text-sm rounded-xl px-4 py-3 mt-5">{error}</p>}
                    <div className="flex gap-3 mt-6">
                        {at > 0 && (
                            <button type="button" onClick={() => go(at - 1)} disabled={busy}
                                className="border border-gray-600 text-gray-300 px-5 py-3 rounded-xl text-sm font-bold hover:border-gray-500 hover:text-white transition">
                                Back
                            </button>
                        )}
                        <button type="submit" disabled={busy}
                            className="flex-1 bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-400 text-white py-3 rounded-xl text-sm font-black transition">
                            {busy ? 'Creating your profile...' : last ? 'Create profile' : 'Continue'}
                        </button>
                    </div>
                </form>
            </div>
        </div>
    );
}
