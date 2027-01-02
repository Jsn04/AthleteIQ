import React, { useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import api from '../api';
import { enter as enterAs } from '../passes';
import { athleteHome, isGymAcademy } from '../homeRoutes';
import Title from '../components/motion/Title';
import ProfileFields from '../components/profile/ProfileFields';
import { STEPS, draftOf, problems, reason, toBody, words } from '../components/profile/profile';
import logo from '../assets/athleteiq_logo_short.svg';
import usePress from '../components/motion/usePress';
import { Go, Problem, success } from './landing/Form';
import './landing/landing.css';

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
    const [state, setState] = useState('idle');
    const busy = state === 'busy' || state === 'done';
    usePress();
    const [made, setMade] = useState(null);
    const form = useRef(null);

    const step = STEPS[at];
    const last = at === STEPS.length - 1;
    const errors = tried ? problems(step.key, draft, gym) : {};

    const go = (to) => {
        setAt(to);
        setTried(false);
        setError('');
        setState('idle');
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
        setState('busy');
        setError('');
        // The server can take a minute to wake. Giving up early would report
        // a saved profile as failed.
        const options = { params: { academy_id: academyId }, timeout: 90000 };
        try {
            const { data } = await api.post('/athletes/join', toBody(draft, gym, true), options);
            // The profile is what matters. A photo can be added again later.
            if (photo) await api.post(`/athletes/${data.id}/photo`, { image: photo }, { ...options, headers: { Authorization: `Bearer ${data.pass}` } }).catch(() => { });
            await success(setState);
            setMade(data);
            window.scrollTo(0, 0);
        } catch (err) {
            setState('failed');
            // A 402 already has its own notice.
            if (err?.response?.status !== 402) {
                setError(err?.response?.status === 429
                    ? 'Too many new profiles at once. Wait a few minutes and try again.'
                    : reason(err, "Your profile didn't save. Your answers are still here, so check your connection and try again."));
            }
        }
    };

    const enter = () => {
        enterAs('athlete', made.pass, { athleteName: made.name, athleteSport: made.sport });
        navigate(athleteHome(), { replace: true });
    };

    if (made) {
        return (
            <div className="landing front min-h-screen bg-paper text-ink flex items-center justify-center p-6">
                <div className="page-enter w-full max-w-md">
                    <span className="inline-flex w-16 h-16 rounded-full border-2 border-go text-go items-center justify-center mb-6">
                        <svg viewBox="0 0 24 24" width="30" height="30" fill="none" stroke="currentColor" strokeWidth="3" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d="m5 12.5 4.5 4.5L19 7.5" /></svg>
                    </span>
                    <Title className="t-title">{`You're in, ${words(made.name)[0]}`}</Title>
                    <p className="text-soft t-body mt-6 mb-12">
                        {academy} can see your profile now. Next time, sign in with your full name and the password you chose.
                    </p>
                    <button type="button" onClick={enter} className="btn-indigo w-full py-4 rounded-xl t-body font-semibold">
                        Start training
                    </button>
                </div>
            </div>
        );
    }

    return (
        <div className="landing front min-h-screen bg-paper text-ink">
            <header className="border-b border-line">
                <div className="cols h-[72px]"><div className="flex items-center justify-between">
                    <img src={logo} alt="AthleteIQ" className="h-12 sm:h-14 w-auto" />
                    <button type="button" onClick={() => navigate('/login')} disabled={busy} className="py-4 t-label font-semibold text-soft hover:text-ink">Cancel</button>
                </div></div>
            </header>

            <form ref={form} onSubmit={next} noValidate key={step.key} className="fade-in cols gap-y-12 py-12 lg:py-24 items-start">
                <div className="lg:col-span-5 lg:sticky lg:top-24">
                    <div className="flex items-center gap-2 mb-6" role="progressbar" aria-label="Your profile" aria-valuemin={1} aria-valuemax={STEPS.length} aria-valuenow={at + 1}>
                        {STEPS.map((s, i) => <span key={s.key} className={`h-1 flex-1 rounded-full ${i <= at ? 'bg-accent' : 'bg-line'}`} />)}
                        <span className="text-soft t-label ml-2">{at + 1} of {STEPS.length}</span>
                    </div>
                    <h1 className="t-title">{gym && step.key === 'sport' ? 'Your goals' : step.title}</h1>
                    <p className="text-soft t-body mt-6">{gym ? step.text.replace('coach', 'trainer') : step.text}</p>
                </div>
                <div className="md:col-span-10 lg:col-start-7 lg:col-span-6">
                    <ProfileFields step={step.key} draft={draft} errors={errors} gym={gym} joining photo={photo} onPhoto={setPhoto}
                        set={(change) => { setDraft((d) => ({ ...d, ...change })); setError(''); setState('idle'); }} />
                    {error && <div className="mt-6"><Problem>{error}</Problem></div>}
                    <div className="flex gap-4 mt-12">
                        {at > 0 && <button type="button" onClick={() => go(at - 1)} disabled={busy} className="border border-line hover:border-soft px-6 py-4 rounded-xl t-body font-semibold text-ink">Back</button>}
                        <Go state={state} busy="Creating your profile..." done="Profile created">{last ? 'Create profile' : 'Continue'}</Go>
                    </div>
                </div>
            </form>
        </div>
    );
}
