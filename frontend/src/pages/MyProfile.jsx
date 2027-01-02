import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useLocation } from 'react-router-dom';
import api from '../api';
import { isGymAcademy } from '../homeRoutes';
import Title from '../components/motion/Title';
import Panel from '../components/common/Panel';
import AthleteShell from '../components/common/AthleteShell';
import PhotoCircle from '../components/profile/PhotoCircle';
import ChangePassword from '../components/profile/ChangePassword';
import ProfileFields from '../components/profile/ProfileFields';
import { Go, Problem, success } from './landing/Form';
import { STEPS, completion, draftOf, problems, reason, sameName, toBody, yearsOf } from '../components/profile/profile';

const EDITABLE = STEPS.filter((s) => s.key !== 'password');

/** Everything the academy has on file about this athlete, to read and to change. */
export default function MyProfile() {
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
    const [go, setGo] = useState('idle'); // what the save button says: idle, busy, done or failed
    const busy = go === 'busy' || go === 'done';
    const form = useRef(null);
    const openEdit = useRef(!!state?.edit);

    const edit = useCallback((from) => {
        setDraft(draftOf(from, gym));
        setTried(false);
        setError('');
        setGo('idle');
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
        setGo('busy');
        setError('');
        const body = toBody(draft, gym);
        try {
            await api.patch(`/athletes/${row.id}`, body, { params: { academy_id: academyId }, timeout: 90000 });
            localStorage.setItem('athleteName', body.name);
            localStorage.setItem('athleteSport', body.sport);
            setRow((r) => ({ ...r, ...body }));
            await success(setGo);
            setDraft(null);
            window.scrollTo(0, 0);
        } catch (err) {
            setError(reason(err, "Your changes didn't save. They are still here, so check your connection and try again."));
            setGo('failed');
        }
    };

    if (row === undefined) return (
        <AthleteShell current="profile" wait />
    );

    const header = (title, action) => (
        <header className="flex flex-wrap justify-between items-center gap-6 mb-6">
            <Title>{title}</Title>
            {action}
        </header>
    );

    if (!row) return (
        <AthleteShell current="profile" problem={{ what: 'Your profile', retry: () => { setRow(undefined); load(); } }} />
    );


    if (draft) return (
        <AthleteShell current="profile" bare>
        <div className="px-5 py-6 md:px-12">
            <form ref={form} onSubmit={save} noValidate className="page-enter max-w-3xl mx-auto" key="edit">
                {header('Edit profile', <button type="button" className="btn-line" disabled={busy} onClick={() => setDraft(null)}>Cancel</button>)}
                <div className="space-y-6">
                    {EDITABLE.map((s) => (
                        <Panel key={s.key} title={gym && s.key === 'sport' ? 'Your goals' : s.title}>
                            <ProfileFields step={s.key} draft={draft} errors={tried ? wrong : {}} gym={gym}
                                set={(change) => { setDraft((d) => ({ ...d, ...change })); setError(''); if (go === 'failed') setGo('idle'); }} />
                        </Panel>
                    ))}
                    <Problem>{error}</Problem>
                    <Go state={go} busy="Saving..." done="Saved">Save changes</Go>
                </div>
            </form>
        </div>
        </AthleteShell>
    );

    const { missing, percent } = completion(row, gym);
    const pair = (...parts) => parts.filter(Boolean).join(', ');
    const line = (label, value) => (
        <div key={label} className="flex justify-between items-center gap-6 min-h-[56px] py-2 border-b border-line last:border-0">
            <dt className="text-soft shrink-0">{label}</dt>
            {value
                ? <dd className="font-semibold text-right break-words min-w-0">{value}</dd>
                : <dd><button type="button" onClick={() => edit(row)} aria-label={`Add ${label.toLowerCase()}`} className="min-h-[44px] px-1 font-semibold underline underline-offset-4 hover:text-soft">Add</button></dd>}
        </div>
    );
    const born = row.date_of_birth
        ? new Date(`${row.date_of_birth.slice(0, 10)}T00:00:00`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric' }) : '';

    return (
        <AthleteShell current="profile">
            <div key="view">
                {header('My profile', <button type="button" onClick={() => edit(row)} className="btn">Edit profile</button>)}

                <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
                    <div className="lg:col-span-4 lg:pr-6 flex flex-col gap-6">
                        <div className="flex items-start gap-6">
                            <PhotoCircle name={row.name} photo={photo} onPick={changePhoto} busy={sending} />
                            <div className="min-w-0 pt-4">
                                <p className="t-sub break-words">{row.name}</p>
                                <p className="mt-1">{pair(row.sport, !gym && row.position)}</p>
                                <p className="text-soft t-label mt-1">{academy}</p>
                            </div>
                        </div>
                        {photoError && <p role="alert" className="text-rest t-label font-semibold">{photoError}</p>}
                        <dl className="grid grid-cols-3 gap-6 border-y border-line py-4">
                            {[['Age', yearsOf(row), ''], ['Height', row.height_cm, 'cm'], ['Weight', row.weight_kg, 'kg']].map(([label, value, unit]) => (
                                <div key={label}>
                                    <dt className="text-soft t-label">{label}</dt>
                                    <dd className="t-sub tabular-nums whitespace-nowrap mt-1">{value ?? '–'}{value != null && unit && <span className="text-soft t-label normal-case"> {unit}</span>}</dd>
                                </div>
                            ))}
                        </dl>
                        {missing.length > 0 && (
                            <button type="button" onClick={() => edit(row)} className="group block w-full text-left">
                                <span className="block font-semibold">Profile {percent}% complete</span>
                                <span className="block h-2 rounded-full bg-line overflow-hidden my-4"><span className="bar-grow block h-full rounded-full bg-soft" style={{ width: `${percent}%` }} /></span>
                                <span className="block text-soft group-hover:text-ink t-label">Still to add: {missing.slice(0, 3).join(', ').toLowerCase()}{missing.length > 3 ? ` and ${missing.length - 3} more` : ''}</span>
                            </button>
                        )}
                    </div>

                    <div className="lg:col-span-8 space-y-6">
                        <Panel title="About you">
                            <dl>
                                {line('Date of birth', born)}
                                {line('Gender', row.gender)}
                                {!gym && line('Position or event', row.position)}
                                {!gym && line('Level', row.level)}
                                {line(gym ? 'Working towards' : 'Season goal', row.goal)}
                            </dl>
                        </Panel>
                        <Panel title="Contacts" note={`Your ${gym ? 'trainer' : 'coach'} can see these.`}>
                            <dl>
                                {line('Your phone', row.phone || (gym && row.parent_phone))}
                                {(!gym || (row.parent_name && row.phone)) && line('Parent', pair(row.parent_name, row.parent_phone))}
                                {!gym && line('Parent email', row.parent_email)}
                                {line('In an emergency', pair(row.emergency_name || (gym && row.parent_name), row.emergency_phone))}
                                {line('Medical notes', row.medical_notes)}
                            </dl>
                        </Panel>
                        <Panel title="Password">
                            <ChangePassword academyId={academyId} name={row.name} coach={gym ? 'trainer' : 'coach'} />
                        </Panel>
                    </div>
                </div>
            </div>
        </AthleteShell>
    );
}
