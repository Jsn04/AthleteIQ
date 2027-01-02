import { enter, leave, outside, passFor, signedIn } from './passes';

beforeEach(() => localStorage.clear());

test('each request goes with the right pass', () => {
    localStorage.setItem('academyId', 'a1');
    localStorage.setItem('academyPass', 'gate');
    expect(passFor('/athletes')).toBe('gate');
    enter('coach', 'mine', { coachSport: '' });
    expect(passFor('/athletes')).toBe('mine');
    expect(passFor('/athletes/7/photo')).toBe('mine');
    // Signing in as somebody else, or a new athlete joining, is the academy's own.
    expect(passFor('https://x.test/auth/athlete-login')).toBe('gate');
    expect(passFor('/athletes/join?academy_id=a1')).toBe('gate');
});

test('nothing of the last person stays', () => {
    localStorage.setItem('academyId', 'a1');
    localStorage.setItem('academyPass', 'gate');
    enter('coach', 'one', { coachSport: 'Cricket' });
    enter('parent', 'two', { parentChildName: 'Asha Rane' });
    expect([localStorage.getItem('coachSport'), localStorage.getItem('pass')]).toEqual([null, 'two']);
    leave();
    expect([signedIn(), localStorage.getItem('pass'), localStorage.getItem('academyPass')]).toEqual([false, null, 'gate']);
});

test('a parent who came by their own link goes back to it', () => {
    expect(outside()).toBe('/');
    localStorage.setItem('academyId', 'a1');
    localStorage.setItem('family', '1');
    expect(outside()).toBe('/family/a1');
    localStorage.setItem('academyPass', 'gate');
    expect(outside()).toBe('/login');
});
