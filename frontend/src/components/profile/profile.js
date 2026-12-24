// An athlete's own profile: the questions, the rules they have to pass and
// what goes to the server. The app asks the same things in the same order
// (app/lib/features/profile), and the server checks them again
// (backend/profiles.py), so the three have to stay in step.

export const SPORTS = [
    'Athletics', 'Badminton', 'Basketball', 'Boxing', 'Cricket', 'Cycling', 'Football', 'Gymnastics',
    'Hockey', 'Judo', 'Kabaddi', 'Karate', 'Rowing', 'Shooting', 'Skating', 'Swimming', 'Table Tennis',
    'Taekwondo', 'Tennis', 'Volleyball', 'Weightlifting', 'Wrestling', 'Other',
];
export const GYM_GOALS = ['Weight Loss', 'Muscle Gain', 'Endurance', 'General Fitness', 'Athletic Performance', 'Rehab'];
export const GENDERS = ['Female', 'Male', 'Other', 'Prefer not to say'];
export const LEVELS = ['Beginner', 'District', 'State', 'National', 'International'];

export const STEPS = [
    { key: 'about', title: 'About you', text: 'So your coach knows who they are looking at.' },
    { key: 'sport', title: 'Your sport', text: 'This shapes your sessions and your score.' },
    { key: 'contacts', title: 'Contacts', text: 'Only your academy can see these.' },
    { key: 'password', title: 'Your password', text: 'You will use it with your name to sign in.' },
];

const TEXTS = [
    'name', 'gender', 'position', 'level', 'height_cm', 'weight_kg', 'goal', 'phone', 'parent_name',
    'parent_phone', 'parent_email', 'emergency_name', 'emergency_phone', 'medical_notes',
];

export const words = (text) => String(text || '').trim().split(/\s+/).filter(Boolean);
export const sameName = (a, b) => words(a).join(' ').toLowerCase() === words(b).join(' ').toLowerCase();

export function ageOn(birth, now = new Date()) {
    const [y, m, d] = String(birth || '').slice(0, 10).split('-').map(Number);
    if (!y || !m || !d) return null;
    const had = now.getMonth() + 1 > m || (now.getMonth() + 1 === m && now.getDate() >= d);
    return now.getFullYear() - y - (had ? 0 : 1);
}

/** The oldest and youngest date of birth that can be picked. */
export function birthRange(now = new Date()) {
    const day = (years) => {
        const month = String(now.getMonth() + 1).padStart(2, '0');
        // The 28th at the latest, so that 29 February never makes a bad date.
        return `${now.getFullYear() - years}-${month}-${String(Math.min(now.getDate(), 28)).padStart(2, '0')}`;
    };
    return { min: day(80), max: day(4) };
}

/** What the form holds, from a saved row or empty for somebody new. */
export function draftOf(row = {}, gym = false) {
    const draft = Object.fromEntries(TEXTS.map((k) => [k, row[k] == null ? '' : String(row[k])]));
    const sport = String(row.sport || '');
    if (gym) {
        // Gym members used to keep their own number and emergency contact in
        // the parent columns.
        draft.phone = draft.phone || draft.parent_phone;
        draft.emergency_name = draft.emergency_name || draft.parent_name;
    }
    return {
        ...draft,
        date_of_birth: String(row.date_of_birth || '').slice(0, 10),
        age: row.age ?? null, // as the coach typed it, before there is a date
        sport,
        goals: gym ? sport.split(',').map((g) => g.trim()).filter(Boolean) : [],
        password: '',
        again: '',
    };
}

export const yearsOf = (d) => ageOn(d.date_of_birth) ?? (d.age ? Number(d.age) : null);
export const isMinor = (d) => (yearsOf(d) ?? 99) < 18;

const isPhone = (t) => /^\d{10,13}$/.test(t.replace(/[\s()+-]/g, ''));
const isEmail = (t) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(t);

/** What is wrong with one step, by field. Empty when it can go on. */
export function problems(step, d, gym = false, joining = true) {
    const found = {};
    const t = (k) => String(d[k] || '').trim();
    const phone = (k, must) => {
        if (t(k) ? !isPhone(t(k)) : must) found[k] = 'Enter a 10-digit number.';
    };
    const between = (k, low, high) => {
        if (t(k) && !(Number(t(k)) >= low && Number(t(k)) <= high)) found[k] = `Between ${low} and ${high}.`;
    };
    if (step === 'about') {
        if (joining && words(d.name).length < 2) found.name = 'Enter your first and last name.';
        // Some squads go by first names, so a changed one can be a single word.
        if (!joining && words(d.name).join(' ').length < 2) found.name = 'Enter your name.';
        const { min, max } = birthRange();
        if (!d.date_of_birth) {
            if (d.age == null) found.date_of_birth = 'Choose your date of birth.';
        } else if (d.date_of_birth < min || d.date_of_birth > max) {
            found.date_of_birth = "That date of birth doesn't look right.";
        }
    }
    if (step === 'sport') {
        if (gym && !d.goals.length) found.sport = 'Pick at least one goal.';
        if (!gym && !d.sport) found.sport = 'Pick your sport.';
        between('height_cm', 80, 250);
        between('weight_kg', 15, 250);
    }
    if (step === 'contacts') {
        phone('phone', gym);
        if (isMinor(d) && !t('parent_name')) found.parent_name = "Enter a parent's name.";
        phone('parent_phone', isMinor(d));
        if (t('parent_email') && !isEmail(t('parent_email'))) found.parent_email = 'That email looks unfinished.';
        phone('emergency_phone', false);
    }
    if (step === 'password') {
        if (d.password.trim().length < 8) found.password = 'At least 8 characters.';
        else if (d.password !== d.again) found.again = 'The two passwords are different.';
    }
    return found;
}

/** The body for the server. Age stays filled in, because pages still read it. */
export function toBody(d, gym = false, joining = false) {
    const t = (k) => String(d[k] || '').trim();
    const number = (k) => (t(k) ? Number(t(k)) : null);
    const body = {
        name: words(d.name).join(' '),
        sport: gym ? d.goals.join(', ') : d.sport,
        date_of_birth: d.date_of_birth || null,
        age: yearsOf(d),
        gender: t('gender'),
        position: t('position'),
        height_cm: number('height_cm'),
        weight_kg: number('weight_kg'),
        goal: t('goal'),
        phone: t('phone'),
        parent_name: t('parent_name'),
        parent_phone: t('parent_phone'),
        parent_email: t('parent_email').toLowerCase(),
        emergency_name: t('emergency_name'),
        emergency_phone: t('emergency_phone'),
        medical_notes: t('medical_notes'),
    };
    return joining
        ? { ...body, password: d.password.trim() }
        : { ...body, level: t('level') };
}

/** What is wrong with a change of password, by field. */
export function passwordProblems({ current, password, again }) {
    if (!current.trim()) return { current: 'Enter your current password.' };
    if (password.trim() === current.trim()) return { password: "Choose a password you aren't using already." };
    return problems('password', { password, again });
}

/**
 * Who to reach about an athlete, for the coach. Gym members who joined before
 * profiles have their emergency contact in the parent fields.
 */
export function contactsOf(row, gym = false) {
    const t = (k) => String(row[k] || '').trim();
    const older = gym && !isMinor(row) && !t('emergency_name') && !t('emergency_phone');
    return {
        emergency: older ? { name: t('parent_name'), phone: t('parent_phone') } : { name: t('emergency_name'), phone: t('emergency_phone') },
        parent: older ? { name: '', phone: '' } : { name: t('parent_name'), phone: t('parent_phone') },
        own: { name: '', phone: t('phone') },
        medical: t('medical_notes'),
    };
}

/** What is still blank, in the order it is worth filling in, and how far along that is. */
export function completion(row, gym = false) {
    const asked = [
        ['Photo', row.photo_at],
        ['Date of birth', row.date_of_birth || row.age],
        ...(gym ? [] : [['Position or event', row.position]]),
        ['Height', row.height_cm],
        ['Weight', row.weight_kg],
        [gym ? 'What you are working towards' : 'Season goal', row.goal],
        ['Phone number', row.phone || row.parent_phone],
        ['Emergency contact', row.emergency_phone],
    ];
    const missing = asked.filter(([, value]) => !value).map(([label]) => label);
    return { missing, percent: Math.round(((asked.length - missing.length) / asked.length) * 100) };
}

/** The server's own words for what went wrong, or `otherwise`. */
export function reason(error, otherwise) {
    const detail = error?.response?.data?.detail;
    return typeof detail === 'string' && detail ? detail : otherwise;
}

/** A photo made small enough to send on a phone network, as base64. */
export function smallPhoto(file) {
    return new Promise((resolve, reject) => {
        const url = URL.createObjectURL(file);
        const img = new Image();
        img.onload = () => {
            URL.revokeObjectURL(url);
            const scale = Math.min(1, 512 / Math.max(img.naturalWidth, img.naturalHeight));
            const canvas = document.createElement('canvas');
            canvas.width = Math.max(1, Math.round(img.naturalWidth * scale));
            canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
            const pen = canvas.getContext('2d');
            pen.fillStyle = '#fff'; // JPEG has no see-through
            pen.fillRect(0, 0, canvas.width, canvas.height);
            pen.drawImage(img, 0, 0, canvas.width, canvas.height);
            resolve(canvas.toDataURL('image/jpeg', 0.78).split(',')[1]);
        };
        img.onerror = () => { URL.revokeObjectURL(url); reject(new Error("That photo couldn't be read. Try a JPEG or PNG.")); };
        img.src = url;
    });
}

export const photoSrc = (base64) =>
    (base64 ? `data:image/${base64.startsWith('/9j/') ? 'jpeg' : 'png'};base64,${base64}` : null);

/** A number for a WhatsApp link: ten digits get India's code, longer ones already have theirs. */
export function whatsappNumber(phone) {
    const digits = String(phone || '').replace(/\D/g, '').replace(/^0+/, '');
    return digits.length === 10 ? `91${digits}` : digits;
}
