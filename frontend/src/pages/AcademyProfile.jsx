import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import CoachShell from '../components/common/CoachShell';
import Panel from '../components/common/Panel';
import Title from '../components/motion/Title';
import UpgradeModal from './UpgradeModal';
import { homeForRole } from '../homeRoutes';
import usePress from '../components/motion/usePress';
import logo from '../assets/athleteiq_logo_short.svg';

export default function AcademyProfile() {
    const navigate = useNavigate();
    usePress();
    const role = localStorage.getItem('role');
    const home = homeForRole(role);
    const [showUpgrade, setShowUpgrade] = useState(false);

    const academyName = localStorage.getItem('academyName') || 'Unknown Academy';
    const plan = localStorage.getItem('plan') || 'free';
    const trialEndsAt = localStorage.getItem('trialEndsAt');

    const trialExpiry = trialEndsAt ? new Date(trialEndsAt) : null;
    const now = new Date();
    const daysLeft = trialExpiry ? Math.max(0, Math.ceil((trialExpiry - now) / (1000 * 60 * 60 * 24))) : 0;
    const trialActive = trialExpiry ? now < trialExpiry : false;
    const trialExpired = plan === 'free' && !trialActive;

    const coach = role === 'coach';
    const open = trialActive || plan === 'paid';
    const features = [
        ['Athlete management', true], ['Wellness check-ins', open], ['AI insights', open],
        ['Session planner', open], ['Mental performance', open], ['Parent portal', true],
    ];
    const line = (label, value, tone = '') => (
        <div className="flex justify-between items-baseline gap-6 py-4 border-b border-line last:border-0"><dt className="text-soft">{label}</dt><dd className={`font-semibold text-right ${tone}`}>{value}</dd></div>
    );
    const page = (
        <div className="page-enter max-w-[1480px] mx-auto">
            {!coach && (
                <div className="flex items-center justify-between gap-6 mb-12">
                    <button type="button" onClick={() => navigate(home)} aria-label="AthleteIQ"><img src={logo} alt="" className="h-12 w-auto" /></button>
                    <button type="button" onClick={() => navigate(home)} className="btn-line">{role ? 'Dashboard' : 'Back'}</button>
                </div>
            )}
            <header className="mb-6">
                <Title>Academy profile</Title>
                <p className="text-soft mt-2">Your academy details and plan</p>
            </header>

            <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
                <Panel title={academyName} className="lg:col-span-7">
                    <dl>
                        {line('Current plan', plan === 'paid' ? 'Pro' : 'Free trial')}
                        {plan === 'free' && line('Trial status', trialExpired ? 'Trial expired' : `${daysLeft} day${daysLeft !== 1 ? 's' : ''} remaining`, trialExpired ? 'text-rest' : daysLeft <= 3 ? 'text-easy' : '')}
                        {plan === 'free' && !trialExpired && line('Expires', trialExpiry?.toLocaleDateString('en-IN', { day: 'numeric', month: 'long', year: 'numeric' }))}
                    </dl>
                    {(plan === 'free' || plan === 'paid') && (
                        <div className="pt-6 mt-2 border-t border-line">
                            <p className="font-semibold">{plan === 'paid' ? 'Upgrade your plan' : trialExpired ? 'Your trial has ended' : 'Upgrade to Pro'}</p>
                            <p className="text-soft mt-1 mb-6 max-w-[36rem]">
                                {plan === 'paid'
                                    ? 'Move to a higher plan for more features and priority support.'
                                    : trialExpired
                                        ? 'Your data is safe. Contact us to continue coaching.'
                                        : 'Unlock unlimited access for your academy.'}
                            </p>
                            <button type="button" onClick={() => setShowUpgrade(true)} className="btn">View plans & upgrade</button>
                        </div>
                    )}
                </Panel>
                <Panel title="Features" className="lg:col-span-5">
                    <dl>{features.map(([label, on]) => <React.Fragment key={label}>{line(label, on ? 'Included' : 'Locked', on ? '' : 'text-rest')}</React.Fragment>)}</dl>
                </Panel>
            </div>

            {showUpgrade && <UpgradeModal onClose={() => setShowUpgrade(false)} />}
        </div>
    );
    return coach ? <CoachShell current="academy">{page}</CoachShell> : <div className="front app min-h-screen bg-paper text-ink px-5 py-6 md:px-12">{page}</div>;
}
