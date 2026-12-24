import { ageOn, completion, contactsOf, draftOf, isMinor, passwordProblems, problems, sameName, toBody, whatsappNumber } from './profile';

const adult = { ...draftOf(), name: ' Asha   Rane ', date_of_birth: '2000-01-02', sport: 'Skating' };
const year = new Date().getFullYear();

test('each step holds back until its answers make sense', () => {
    expect(problems('about', draftOf())).toEqual({ name: expect.any(String), date_of_birth: expect.any(String) });
    expect(problems('about', adult)).toEqual({});
    expect(problems('about', { ...adult, date_of_birth: `${year}-01-01` }).date_of_birth).toBeTruthy();
    expect(problems('sport', draftOf()).sport).toBeTruthy();
    expect(problems('sport', draftOf({}, true), true).sport).toMatch('goal');
    expect(problems('sport', { ...adult, height_cm: 'tall', weight_kg: '400' })).toEqual({ height_cm: 'Between 80 and 250.', weight_kg: 'Between 15 and 250.' });
    expect(problems('password', { ...adult, password: 'short', again: 'short' }).password).toBeTruthy();
    expect(problems('password', { ...adult, password: 'longenough', again: 'different' }).again).toBeTruthy();
    expect(problems('password', { ...adult, password: 'longenough', again: 'longenough' })).toEqual({});
});

test('under 18, a parent has to be reachable, in a gym too', () => {
    const child = { ...adult, date_of_birth: `${year - 12}-01-01` };
    expect(isMinor(child)).toBe(true);
    expect(Object.keys(problems('contacts', child))).toEqual(['parent_name', 'parent_phone']);
    expect(problems('contacts', { ...child, phone: '9876543210' }, true).parent_name).toBeTruthy();
    expect(problems('contacts', { ...child, parent_name: 'Ila Rane', parent_phone: '+91 98765 43210' })).toEqual({});
    expect(problems('contacts', adult)).toEqual({});
    expect(problems('contacts', adult, true).phone).toBeTruthy();
});

test('an athlete the coach added can save without a date of birth or a name change', () => {
    const d = draftOf({ name: 'Kanan', age: 19, sport: 'Skating', level: 'State' });
    expect(problems('about', d, false, false)).toEqual({});
    const body = toBody(d);
    expect(body).toMatchObject({ age: 19, date_of_birth: null, level: 'State' });
    expect(body.name).toBe('Kanan');
    expect(toBody({ ...d, name: ' Kanan  Rao ' }).name).toBe('Kanan Rao');
    expect(problems('about', { ...d, name: ' ' }, false, false).name).toBeTruthy();
    expect(body).not.toHaveProperty('password');
});

test('a new profile goes out tidied and without a level', () => {
    const body = toBody({ ...adult, password: ' longenough ', height_cm: '171.5' }, false, true);
    expect(body).toMatchObject({ name: 'Asha Rane', password: 'longenough', height_cm: 171.5, weight_kg: null });
    expect(body).not.toHaveProperty('level');
});

test('small helpers', () => {
    expect(ageOn('2010-12-24', new Date(2026, 11, 23))).toBe(15);
    expect(ageOn('2010-12-23', new Date(2026, 11, 23))).toBe(16);
    expect(sameName(' asha  RANE', 'Asha Rane')).toBe(true);
    expect(whatsappNumber('98765 43210')).toBe('919876543210');
    expect(whatsappNumber('+91 98765 43210')).toBe('919876543210');
    expect(whatsappNumber('09876543210')).toBe('919876543210');
    expect(completion({}).percent).toBe(0);
    expect(completion({ photo_at: 1, age: 1, height_cm: 1, weight_kg: 1, goal: 1, phone: 1, emergency_phone: 1 }, true)).toEqual({ missing: [], percent: 100 });
});

test('a change of password needs the old one and a new one twice', () => {
    expect(passwordProblems({ current: '', password: 'longenough', again: 'longenough' })).toHaveProperty('current');
    expect(passwordProblems({ current: 'ashar123', password: 'short', again: 'short' })).toHaveProperty('password');
    expect(passwordProblems({ current: 'longenough', password: 'longenough', again: 'longenough' })).toHaveProperty('password');
    expect(passwordProblems({ current: 'ashar123', password: 'longenough', again: 'longenougj' })).toHaveProperty('again');
    expect(passwordProblems({ current: 'ashar123', password: 'longenough', again: 'longenough' })).toEqual({});
});

test("the coach sees the right person for an emergency", () => {
    const old = { age: 30, parent_name: 'Ravi', parent_phone: '9876543210' };
    expect(contactsOf(old, true).emergency).toEqual({ name: 'Ravi', phone: '9876543210' });
    expect(contactsOf(old, true).parent.name).toBe('');
    expect(contactsOf(old).emergency.phone).toBe('');
    expect(contactsOf({ ...old, age: 15 }, true).parent.name).toBe('Ravi');
    expect(contactsOf({ medical_notes: ' Asthma ' }).medical).toBe('Asthma');
});

// Printed for the check against the server's own rules.
test('bodies for the server', () => {
    const child = { ...adult, date_of_birth: `${year - 12}-01-01`, parent_name: 'Ila Rane', parent_phone: '+91 98765 43210' };
    const gym = { ...draftOf({}, true), name: 'Dev Shah', date_of_birth: '1999-05-05', goals: ['Rehab', 'Endurance'], phone: '9876543210' };
    const all = [[adult, false], [child, false], [gym, true]].map(([d, g]) => toBody({ ...d, password: 'longenough', again: 'longenough' }, g, true));
    if (process.env.BODIES) require('fs').writeFileSync(process.env.BODIES, JSON.stringify(all));
    expect(all).toHaveLength(3);
});
