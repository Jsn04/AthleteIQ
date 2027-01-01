import { useCallback, useEffect, useRef, useState } from 'react';
import api from './api';

/**
 * What the server said, kept while the site is open. A page shows what is
 * already known at once and asks for news behind it, each part on its own, so
 * one slow or lost answer never holds up the rest of the page.
 */
const kept = new Map();
const asking = new Map();
let era = 0;
let turn = 0;

const keyOf = (path, params = {}) => `${path}?${Object.keys(params).sort().map((k) => `${k}=${params[k]}`).join('&')}`;

/** Someone signed out or in: nothing of the last person stays. */
export function forget() {
  kept.clear();
  asking.clear();
  era += 1;
}

export const peek = (path, params) => kept.get(keyOf(path, params))?.data;
export const keep = (path, params, data) => { turn += 1; kept.set(keyOf(path, params), { data, at: Date.now(), turn }); };

/**
 * One GET. Two parts of a page that want the same thing share the request.
 * `fresh` (ms): how old a kept answer may be. `again`: right after saving,
 * do not join a request that began before.
 */
export function ask(path, params = {}, { fresh = 0, timeout = 15000, again = false } = {}) {
  const key = keyOf(path, params);
  const had = kept.get(key);
  if (!again && had && Date.now() - had.at < fresh) return Promise.resolve(had.data);
  if (!again && asking.has(key)) return asking.get(key);
  const began = era;
  turn += 1;
  const mine = turn;
  const p = api.get(path, { params, timeout, _retried: true }).then(({ data }) => {
    if (began !== era) return data;
    // A request that began later has already answered: that one is right.
    const now = kept.get(key);
    if (now && now.turn > mine) return now.data;
    kept.set(key, { data, at: Date.now(), turn: mine });
    return data;
  }).finally(() => { if (asking.get(key) === p) asking.delete(key); });
  asking.set(key, p);
  return p;
}

/**
 * Keeps one thing from the server on the page. `loading` is only true while
 * there is nothing to show yet; `failed` only when there is nothing and the
 * last try did not work (it keeps trying by itself). `every` (ms) asks again
 * while the tab is being looked at. A null path waits.
 */
export function useLive(path, params, { every = 0, fresh = 0, timeout } = {}) {
  const key = path ? keyOf(path, params) : null;
  const args = useRef();
  args.current = { path, params, fresh, timeout };
  const [state, setState] = useState({ key: null });
  const mine = state.key === key ? state : { data: key ? kept.get(key)?.data : undefined };

  const load = useCallback(async (again = false) => {
    if (!key) return undefined;
    const a = args.current;
    try {
      const data = await ask(a.path, a.params, { fresh: again ? 0 : a.fresh, timeout: a.timeout, again });
      setState({ key, data, at: Date.now() });
      return data;
    } catch (err) {
      setState({ key, data: kept.get(key)?.data, failed: true, status: err?.response?.status, tries: Date.now() });
      return undefined;
    }
  }, [key]);

  useEffect(() => { load(); }, [load]);

  useEffect(() => {
    if (!every || !key) return undefined;
    const tick = () => { if (!document.hidden) load(); };
    const iv = setInterval(tick, every);
    document.addEventListener('visibilitychange', tick);
    return () => { clearInterval(iv); document.removeEventListener('visibilitychange', tick); };
  }, [every, key, load]);

  // Nothing on the page yet: try again by itself.
  const empty = mine.failed && mine.data === undefined;
  useEffect(() => {
    if (!empty) return undefined;
    const t = setTimeout(() => load(), 5000);
    return () => clearTimeout(t);
  }, [empty, mine.tries, load]);

  return {
    data: mine.data,
    at: mine.at,
    loading: !!key && mine.data === undefined && !mine.failed,
    failed: !!empty,
    status: mine.status,
    reload: useCallback(() => load(true), [load]),
  };
}

const KINDS = { insights: '/ai/insights/', risks: '/ai/injury-risk/' };
const AT_ONCE = 8;
export const aiPath = (kind, name) => KINDS[kind] + encodeURIComponent(name);

/**
 * Readiness and injury risk for a whole squad. One request brings every score
 * the server has ready; only the athletes it has nothing for are asked one by
 * one, a few at a time, so opening another page never waits behind them.
 * `stamp` changes when there is something new to score.
 */
export function useSquad(academyId, names, { kinds = ['insights', 'risks'], stamp = '' } = {}) {
  const [, draw] = useState(0);
  const [done, setDone] = useState('');
  const list = names.join('\n');
  const what = kinds.join();
  const job = `${academyId}|${list}|${stamp}|${what}`;
  const failed = useRef({});

  useEffect(() => {
    if (!list || !academyId) return undefined;
    let here = true;
    const show = () => { if (here) draw((n) => n + 1); };
    (async () => {
      const ready = await ask('/ai/squad-scores', { academy_id: academyId }, { again: true }).catch(() => null);
      if (!here) return;
      const wanted = [];
      list.split('\n').forEach((name) => what.split(',').forEach((kind) => {
        const got = ready?.[kind]?.[name];
        if (got) keep(aiPath(kind, name), { academy_id: academyId }, got);
        else wanted.push([kind, name]);
      }));
      show();
      const next = async () => {
        while (here && wanted.length) {
          const [kind, name] = wanted.shift();
          const path = aiPath(kind, name);
          try { await ask(path, { academy_id: academyId }, { timeout: 30000 }); } catch { failed.current[path] = true; }
          show();
        }
      };
      await Promise.all(Array.from({ length: AT_ONCE }, next));
      if (here) setDone(job);
    })();
    return () => { here = false; };
  }, [academyId, list, what, job]);

  const out = { ready: done === job || !list };
  kinds.forEach((kind) => {
    out[kind] = {};
    names.forEach((name) => {
      const path = aiPath(kind, name);
      const got = peek(path, { academy_id: academyId });
      if (got !== undefined) out[kind][name] = got;
      else if (failed.current[path]) out[kind][name] = null;
    });
  });
  return out;
}
