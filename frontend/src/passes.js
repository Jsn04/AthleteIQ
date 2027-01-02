// Who is signed in on this device. The server gives a pass at sign-in and
// wants it with every request (backend/access.py); without it, it answers nothing.

const PERSON = ['role', 'pass', 'athleteName', 'athleteSport', 'coachSport', 'parentChildName', 'userId', 'coachId', 'coachFirstPassword'];
const ACADEMY = ['academyId', 'academyName', 'academyType', 'academyPass', 'plan', 'trialEndsAt', 'sessionTime'];
export const SIGN_IN_AGAIN = 'Please sign in again.'; // the server's words, as in access.py
// Before anybody has said who they are, the academy itself is asking.
const AT_THE_DOOR = /\/(auth\/(coach|athlete)-login|athletes\/join)(\?|$)/;
// These give a new pass, because the old one went with the old password or name.
const RENEWS = /\/(auth\/(coach|athlete)-password|athletes\/[^/?]+)(\?|$)/;

const get = (k) => localStorage.getItem(k) || '';
const drop = (keys) => keys.forEach((k) => localStorage.removeItem(k));

/** The person leaves; the academy stays signed in on this device. */
export function leave() {
    Object.keys(sessionStorage).forEach((k) => { if (k.startsWith('unlocked_')) sessionStorage.removeItem(k); });
    drop(PERSON);
}

/** Somebody has signed in. `who` is what the pages remember about them. */
export function enter(role, pass, who = {}) {
    leave();
    localStorage.setItem('role', role);
    localStorage.setItem('pass', pass);
    Object.entries(who).forEach(([k, v]) => { if (v) localStorage.setItem(k, v); });
}

/** Where to go after leaving. A parent who came by their own link goes back to it. */
export const outside = () => (get('academyPass') ? '/login' : get('academyId') && get('family') ? `/family/${get('academyId')}` : '/');

export const signedIn = () => !!get('academyId') && !!get('role') && !!get('pass');
export const academyIn = () => !!get('academyId') && !!get('academyPass');

/** The pass for this request. */
export const passFor = (url) => (AT_THE_DOOR.test(url) ? get('academyPass') : get('role') ? get('pass') : get('academyPass'));

/** Keeps a renewed pass, and sends somebody whose pass is no longer good to sign in. */
export function listen(instance, base) {
    const ours = (config) => { const url = String(config?.url || ''); return !/^https?:/.test(url) || url.startsWith(base); };
    instance.interceptors.request.use((config) => {
        const pass = ours(config) && passFor(config.url || '');
        if (pass && !config.headers.Authorization) config.headers.Authorization = `Bearer ${pass}`;
        return config;
    });
    instance.interceptors.response.use((res) => {
        if (get('role') && typeof res.data?.pass === 'string' && res.config.method !== 'get' && RENEWS.test(res.config.url || '')) localStorage.setItem('pass', res.data.pass);
        return res;
    }, (error) => {
        if (error?.response?.status === 401 && error.response.data?.detail === SIGN_IN_AGAIN && ours(error.config)) {
            const person = !!get('role') && !AT_THE_DOOR.test(error.config.url || '');
            // An answer to somebody who has already left changes nothing.
            const sent = String(error.config.headers?.Authorization || '').slice(7);
            if (sent === (passFor(error.config.url || '') || '')) {
                leave();
                if (!person) drop(ACADEMY);
                if (window.location.pathname !== outside()) window.location.assign(outside());
            }
        }
        return Promise.reject(error);
    });
}
