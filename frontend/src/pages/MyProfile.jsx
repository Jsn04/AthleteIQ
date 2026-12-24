import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import api from '../api';
import { athleteHome, isGymAcademy } from '../homeRoutes';
import Title from '../components/motion/Title';
import LoadingSkeleton from '../components/common/LoadingSkeleton';
import PhotoCircle from '../components/profile/PhotoCircle';
import ChangePassword from '../components/profile/ChangePassword';
import ProfileFields from '../components/profile/ProfileFields';
import { STEPS, completion, draftOf, problems, reason, sameName, toBody, yearsOf } from '../components/profile/profile';

const EDITABLE = STEPS.filter((s) => s.key !== 'password');

const Section = ({ title, note, children }) => (
    <section className="bg-gray-800 rounded-2xl p-5 border border-gray-700 mb-4">
        <h2 className="text-xs font-black uppercase tracking-widest text-gray-500 mb-3">{title}</h2>
        {children}
        {note && <p className="text-gray-500 text-xs mt-3">{note}</p>}
    </section>
);

/** Everything the academy has on file about this athlete, to read and to change. */
export default function MyProfile() {
    const navigate = useNavigate();
    const { state } = useLocation();
    const gym = isGymAcademy();
    const academyId = localStorage.getItem('academyId') || '';
    const academy = localStorage.getItem('academyName') || '';
    const name = localStorage.getItem('athleteName') || '';

    const [row, setRow] = useState(undefined); // undefined while loading, null when it failed
    const [photo, setPhoto] = useState(null);
    const [sending, setSending] = useState(false);
    const [photoError, setPhotoError] = useState('');
    const [draft, setDraft] = useState(null); // set while editing
    const [tried, setTried] = useState(false);
    const [error, setError] = useState('');
    const [busy, setBusy] = useState(false);
    const form = useRef(null);
    const openEdit = useRef(!!state?.edit);

    const edit = useCallback((from) => {
        setDraft(draftOf(from, gym));
        setTried(false);
        setError('');
        window.scrollTo(0, 0);
    }, [gym]);

    const load = useCallback(async () => {
        try {
            const { data } = await api.get('/athletes', { params: { academy_id: academyId } });
            const mine = (data || []).find((a) => sameName(a.name, name)) || null;
            setRow(mine);
            if (mine && openEdit.current) { openEdit.current = false; edit(mine); }
            if (mine?.photo_at) {
                const got = await api.get(`/athletes/${mine.id}/photo`, { params: { academy_id: academyId } }).catch(() => null);
                setPhoto(got?.data?.image || null);
            }
        } catch { setRow(null); }
    }, [academyId, name, edit]);

    useEffect(() => { load(); }, [load]);

    const changePhoto = async (image) => {
        const before = photo;
        setPhoto(image);
        setSending(true);
        setPhotoError('');
        try {
            const { data } = await api.post(`/athletes/${row.id}/photo`, { image }, { params: { academy_id: academyId }, timeout: 90000 });
            setRow((r) => ({ ...r, photo_at: data?.photo_at || new Date().toISOString() }));
        } catch (err) {
            setPhoto(before);
            setPhotoError(reason(err, "Your photo didn't save. Check your connection and try again."));
        } finally { setSending(false); }
    };

    const wrong = draft ? Object.assign({}, ...EDITABLE.map((s) => problems(s.key, draft, gym, false))) : {};

    const save = async (e) => {
        e.preventDefault();
        if (busy) return;
        if (Object.keys(wrong).length) {
            setTried(true);
            setError(Object.values(wrong)[0]);
            requestAnimationFrame(() => form.current?.querySelector('[aria-invalid="true"]')?.focus());
            return;
        }
        setBusy(true);
        setError('');
        const body = toBody(draft, gym);
        try {
            await api.patch(`/athletes/${row.id}`, body, { params: { academy_id: academyId }, timeout: 90000 });
            localStorage.setItem('athleteName', body.name);
            localStorage.setItem('athleteSport', body.sport);
            setRow((r) => ({ ...r, ...body }));
            setDraft(null);
            window.scrollTo(0, 0);
        } catch (err) {
            setError(reason(err, "Your changes didn't save. They are still here, so check your connection and try again."));
        } finally { setBusy(false); }
    };

    if (row === undefined) return (
        <div className="min-h-screen bg-gray-900 p-4 md:p-8"><div className="fade-in max-w-2xl mx-auto"><LoadingSkeleton type="profile" /></div></div>
    );

    const header = (title, action) => (
        <div className="flex justify-between items-center gap-3 mb-6 flex-wrap">
            <Title className="text-3xl font-black tracking-tight">{title}</Title>
            {action}
        </div>
    );
    const quiet = 'border border-gray-600 text-gray-400 px-4 py-2 rounded-xl text-sm hover:border-blue-500 hover:text-blue-400 transition';

    if (!row) return (
        <div className="min-h-screen bg-gray-900 text-white p-4 md:p-8">
            <div className="page-enter max-w-2xl mx-auto">
                {header('My profile', <button type="button" className={quiet} onClick={() => navigate(athleteHome())}>← Dashboard</button>)}
                <div className="bg-gray-800 rounded-2xl p-10 text-center border border-gray-700">
                    <p className="text-gray-300 text-sm mb-5">Your profile didn't load.</p>
                    <button type="button" onClick={() => { setRow(undefined); load(); }} className="bg-indigo-600 hover:bg-indigo-500 text-white px-6 py-2.5 rounded-xl font-bold text-sm transition">Try again</button>
                </div>
            </div>
        </div>
    );

    if (draft) return (
        <div className="min-h-screen bg-gray-900 text-white p-4 md:p-8">
            <form ref={form} onSubmit={save} noValidate className="page-enter max-w-2xl mx-auto" key="edit">
                {header('Edit profile', <button type="button" className={quiet} disabled={busy} onClick={() => setDraft(null)}>Cancel</button>)}
                {EDITABLE.map((s) => (
                    <Section key={s.key} title={gym && s.key === 'sport' ? 'Your goals' : s.title}>
                        <ProfileFields step={s.key} draft={draft} errors={tried ? wrong : {}} gym={gym}
                            set={(change) => { setDraft((d) => ({ ...d, ...change })); setError(''); }} />
                    </Section>
                ))}
                {error && <p role="alert" className="bg-rose-500/10 border border-rose-500/30 text-rose-300 text-sm rounded-xl px-4 py-3 mb-4">{error}</p>}
                <button type="submit" disabled={busy} className="w-full bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-700 disabled:text-gray-400 text-white py-3.5 rounded-xl text-sm font-black transition">
                    {busy ? 'Saving...' : 'Save changes'}
                </button>
            </form>
        </div>
    );

    const { missing, percent } = completion(row, gym);
    const pair = (...parts) => parts.filter(Boolean).join(' · ');
    const line = (label, value) => (
        <div key={label} className="flex justify-between items-center gap-4 bg-gray-900/50 rounded-xl px-4 py-3 border border-gray-700/50">
            <p className="text-gray-400 text-sm shrink-0">{label}</p>
            {value
                ? <p className="text-white text-sm font-bold text-right break-words min-w-0">{value}</p>
                : <button type="button" onClick={() => edit(row)} aria-label={`Add ${label.toLowerCase()}`} className="text-indigo-400 hover:text-indigo-300 text-sm font-bold transition">Add</button>}
        </div>
    );
    const born = row.date_of_birth
        ? new Date(`${row.date_of_birth.slice(0, 10)}T00:00:00`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' }) : '';

    return (
        <div className="min-h-screen bg-gray-900 text-white p-4 md:p-8">
            <div className="page-enter max-w-2xl mx-auto" key="view">
                {header('My profile', (
                    <div className="flex gap-2">
                        <button type="button" className={quiet} onClick={() => navigate(athleteHome())}>← Dashboard</button>
                        <button type="button" onClick={() => edit(row)} className="bg-indigo-600 hover:bg-indigo-500 text-white px-4 py-2 rounded-xl text-sm font-bold transition">Edit profile</button>
                    </div>
                ))}

                <div className="bg-gray-800 rounded-2xl p-6 border border-gray-700 mb-4 text-center">
                    <PhotoCircle name={row.name} photo={photo} onPick={changePhoto} busy={sending} />
                    {photoError && <p role="alert" className="text-rose-400 text-xs font-bold mt-1">{photoError}</p>}
                    <p className="text-2xl font-black tracking-tight mt-3 break-words">{row.name}</p>
                    <p className="text-gray-400 text-sm mt-1">{pair(row.sport, !gym && row.position)}</p>
                    <p className="text-gray-500 text-xs mt-0.5">{academy}</p>
                    <div className="grid grid-cols-3 gap-3 mt-5">
                        {[['Age', yearsOf(row), ''], ['Height', row.height_cm, 'cm'], ['Weight', row.weight_kg, 'kg']].map(([label, value, unit]) => (
                            <div key={label} className="bg-gray-900/50 rounded-xl px-1 py-3 border border-gray-700/50">
                                <p className="text-xl sm:text-2xl font-black whitespace-nowrap">{value ?? '–'}{value != null && unit && <span className="text-gray-400 text-xs font-bold"> {unit}</span>}</p>
                                <p className="text-gray-500 text-xs mt-0.5">{label}</p>
                            </div>
                        ))}
                    </div>
                </div>

                {missing.length > 0 && (
                    <button type="button" onClick={() => edit(row)} className="block w-full text-left bg-gray-800 hover:bg-gray-700/60 rounded-2xl p-5 border border-indigo-500/30 mb-4 transition">
                        <p className="text-white font-black text-sm">Profile {percent}% complete</p>
                        <div className="w-full bg-gray-900 rounded-full h-1.5 overflow-hidden my-3"><div className="bar-grow h-full bg-indigo-500" style={{ width: `${percent}%` }} /></div>
                        <p className="text-gray-400 text-xs">Still to add: {missing.slice(0, 3).join(', ').toLowerCase()}{missing.length > 3 ? ` and ${missing.length - 3} more` : ''}</p>
                    </button>
                )}

                <Section title="About you">
                    <div className="space-y-2">
                        {line('Date of birth', born)}
                        {line('Gender', row.gender)}
                        {!gym && line('Position or event', row.position)}
                        {!gym && line('Level', row.level)}
                        {line(gym ? 'Working towards' : 'Season goal', row.goal)}
                    </div>
                </Section>
                <Section title="Contacts" note={`Your ${gym ? 'trainer' : 'coach'} can see these.`}>
                    <div className="space-y-2">
                        {line('Your phone', row.phone || (gym && row.parent_phone))}
                        {(!gym || (row.parent_name && row.phone)) && line('Parent', pair(row.parent_name, row.parent_phone))}
                        {!gym && line('Parent email', row.parent_email)}
                        {line('In an emergency', pair(row.emergency_name || (gym && row.parent_name), row.emergency_phone))}
                        {line('Medical notes', row.medical_notes)}
                    </div>
                </Section>
                <Section title="Password">
                    <ChangePassword academyId={academyId} name={row.name} coach={gym ? 'trainer' : 'coach'} />
                </Section>
            </div>
        </div>
    );
}
