import React, { useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import api from '../api';
import { forget } from '../data';
import { enter } from '../passes';
import usePress from '../components/motion/usePress';
import { Go, Input, Problem, success } from './landing/Form';
import logo from '../assets/athleteiq_logo_short.svg';
import './landing/landing.css';

/** What a parent types to open one child's page, here and on the academy's own sign-in page. */
export function FindChild({ academyId, onIn }) {
    const [name, setName] = useState('');
    const [code, setCode] = useState('');
    const [error, setError] = useState('');
    const [state, setGo] = useState('idle');
    const go = async (e) => {
        e.preventDefault();
        if (state === 'busy' || state === 'done') return;
        if (!name.trim() || !code.trim()) { setError("Enter your child's full name and the code."); return; }
        setGo('busy');
        setError('');
        try {
            const { data } = await api.post('/auth/parent-login', { academy_id: academyId, athlete_name: name.trim(), code: code.trim() }, { timeout: 90000 });
            await success(setGo);
            forget();
            enter('parent', data.pass, { parentChildName: data.athlete_name });
            onIn(data);
        } catch (err) {
            setGo('failed');
            const status = err?.response?.status;
            setError(status === 401 ? "That name and code don't match. Check the spelling, or ask the coach for the code."
                : status === 429 ? 'Too many tries. Wait a minute and try again.' : 'Could not open it. Check your connection and try again.');
        }
    };
    return (
        <form onSubmit={go} className="space-y-4" noValidate>
            <Input id="login-name" label="Your child's full name" type="text" value={name} autoComplete="off" placeholder="First and last name" onChange={(e) => { setName(e.target.value); setError(''); setGo('idle'); }} />
            <Input id="parent-code" label="Parent code" type="text" value={code} autoComplete="off" autoCapitalize="characters" spellCheck="false" maxLength={9} placeholder="6 letters and numbers" onChange={(e) => { setCode(e.target.value.toUpperCase()); setError(''); setGo('idle'); }} />
            <Problem>{error}</Problem>
            <Go state={state} busy="Opening" done="Opened">See their progress</Go>
            <p className="text-gray-400 text-sm leading-relaxed">No code? The coach can send it to you. It opens only your child's page.</p>
        </form>
    );
}

/** The link a coach sends a parent. It needs no academy password. */
export default function Family() {
    const { academyId } = useParams();
    const navigate = useNavigate();
    usePress();
    useEffect(() => { forget(); }, []);
    const opened = (data) => {
        // Another academy may have been open on this device before.
        ['academyPass', 'trialEndsAt', 'sessionTime'].forEach((k) => localStorage.removeItem(k));
        localStorage.setItem('academyId', data.academy_id);
        localStorage.setItem('academyName', data.academy_name);
        localStorage.setItem('academyType', data.academy_type);
        localStorage.setItem('family', '1');
        navigate('/parent', { replace: true });
    };
    return (
        <div className="landing min-h-screen bg-gray-950 text-white flex flex-col">
            <header className="border-b border-white/[0.06]"><div className="max-w-[1360px] mx-auto px-4 sm:px-8 h-[72px] flex items-center"><img src={logo} alt="AthleteIQ" className="h-14 w-auto" /></div></header>
            <main className="flex-1 w-full max-w-md mx-auto px-4 py-12 sm:py-20">
                <h1 className="display door-title text-gray-100">Find your child</h1>
                <p className="text-gray-300 text-lg leading-relaxed mt-4 mb-8">See how training is going, how they feel, and the weekly report.</p>
                <FindChild academyId={academyId} onIn={opened} />
            </main>
        </div>
    );
}
