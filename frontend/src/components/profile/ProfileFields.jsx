import React, { useId } from 'react';
import Chips from '../checkin/Chips';
import PhotoCircle from './PhotoCircle';
import { SPORTS, GYM_GOALS, GENDERS, LEVELS, birthRange, isMinor, yearsOf } from './profile';

const BOX = 'w-full bg-gray-900 border rounded-xl px-4 py-3 text-white placeholder-gray-600 focus:outline-none transition text-sm';

export function Field({ label, optional, error, lines, end, ...input }) {
    const id = useId();
    const Tag = lines ? 'textarea' : 'input';
    return (
        <div>
            <label htmlFor={id} className="flex justify-between text-gray-300 text-sm font-bold mb-2">
                <span>{label}{optional && <span className="text-gray-500 font-normal"> (optional)</span>}</span>
                {end && <span className="text-gray-400 font-normal">{end}</span>}
            </label>
            <Tag id={id} rows={lines} aria-invalid={!!error} aria-describedby={error ? `${id}-e` : undefined} {...input}
                className={`${BOX} ${error ? 'border-rose-500/60' : 'border-gray-700 focus:border-indigo-500'}`} />
            {error && <p id={`${id}-e`} className="text-rose-400 text-xs font-bold mt-1.5">{error}</p>}
        </div>
    );
}

const Pick = ({ label, optional, error, children }) => (
    <div>
        <p className="text-gray-300 text-sm font-bold mb-2">{label}{optional && <span className="text-gray-500 font-normal"> (optional)</span>}</p>
        {children}
        {error && <p className="text-rose-400 text-xs font-bold mt-1.5" role="alert">{error}</p>}
    </div>
);

const Heading = ({ children }) => <h3 className="text-white font-black text-sm pt-3">{children}</h3>;

/**
 * The questions of one step. `set` takes the changed fields. A name is how
 * every check-in is filed, so it can only be typed when `joining`.
 */
export default function ProfileFields({ step, draft: d, set, errors = {}, gym, joining, photo, onPhoto }) {
    const text = (key, label, more) => (
        <Field label={label} value={d[key]} error={errors[key]} onChange={(e) => set({ [key]: e.target.value })} {...more} />
    );
    const one = (key) => (v) => set({ [key]: d[key] === v ? '' : v });
    const tel = { type: 'tel', inputMode: 'tel', placeholder: '10 digits', maxLength: 16 };

    if (step === 'about') {
        const years = d.date_of_birth ? yearsOf(d) : null;
        return (
            <div className="space-y-5">
                {joining && (
                    <>
                        <div className="flex justify-center"><PhotoCircle name={d.name} photo={photo} onPick={onPhoto} /></div>
                        {text('name', 'Full name', { placeholder: 'First and last name', autoComplete: 'name', maxLength: 80 })}
                    </>
                )}
                {text('date_of_birth', 'Date of birth', { type: 'date', ...birthRange(), end: years > 0 && years < 100 ? `${years} years` : '', style: { colorScheme: 'dark' } })}
                <Pick label="Gender" optional><Chips label="Gender" options={GENDERS} picked={[d.gender]} onToggle={one('gender')} /></Pick>
            </div>
        );
    }

    if (step === 'sport') {
        return (
            <div className="space-y-5">
                {gym ? (
                    <Pick label="Goals" error={errors.sport}>
                        <Chips label="Goals" options={GYM_GOALS} picked={d.goals}
                            onToggle={(g) => set({ goals: d.goals.includes(g) ? d.goals.filter((x) => x !== g) : [...d.goals, g] })} />
                    </Pick>
                ) : (
                    <>
                        <Pick label="Sport" error={errors.sport}>
                            {/* A sport the coach typed in themselves stays on offer. */}
                            <Chips label="Sport" options={!d.sport || SPORTS.includes(d.sport) ? SPORTS : [d.sport, ...SPORTS]}
                                picked={[d.sport]} onToggle={(s) => set({ sport: s })} />
                        </Pick>
                        {text('position', 'Position or event', { placeholder: 'Goalkeeper, 500 m sprint, spin bowler', maxLength: 60 })}
                        {!joining && <Pick label="Level" optional><Chips label="Level" options={LEVELS} picked={[d.level]} onToggle={one('level')} /></Pick>}
                    </>
                )}
                <div className="grid grid-cols-2 gap-3">
                    {text('height_cm', 'Height', { placeholder: 'cm', inputMode: 'decimal', maxLength: 5 })}
                    {text('weight_kg', 'Weight', { placeholder: 'kg', inputMode: 'decimal', maxLength: 5 })}
                </div>
                {text('goal', gym ? 'What are you working towards?' : 'Season goal', {
                    lines: 2, maxLength: 200, placeholder: gym ? 'Run 5 km without stopping' : 'Reach the state final in March',
                })}
            </div>
        );
    }

    if (step === 'contacts') {
        const minor = isMinor(d);
        return (
            <div className="space-y-5">
                {text('phone', 'Your phone', tel)}
                {(!gym || minor) && (
                    <>
                        <Heading>{minor ? 'Parent or guardian' : 'Parent (optional)'}</Heading>
                        {text('parent_name', "Parent's name", { placeholder: 'Full name', maxLength: 80 })}
                        {text('parent_phone', "Parent's phone", tel)}
                        {text('parent_email', "Parent's email, for the weekly report", { type: 'email', placeholder: 'name@example.com', maxLength: 120 })}
                    </>
                )}
                <Heading>In an emergency</Heading>
                {text('emergency_name', 'Who to call', { placeholder: 'Name', maxLength: 80 })}
                {text('emergency_phone', 'Their phone', tel)}
                {text('medical_notes', `Medical notes your ${gym ? 'trainer' : 'coach'} should know`, {
                    lines: 3, maxLength: 500, placeholder: 'Asthma, allergies, an old injury',
                })}
            </div>
        );
    }

    return (
        <div className="space-y-5">
            {text('password', 'Choose a password', { type: 'password', placeholder: 'At least 8 characters', autoComplete: 'new-password' })}
            {text('again', 'Type it again', { type: 'password', placeholder: 'The same password', autoComplete: 'new-password' })}
        </div>
    );
}
