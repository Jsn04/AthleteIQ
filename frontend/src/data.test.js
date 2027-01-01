import api from './api';
import { ask, forget, keep, peek } from './data';

jest.mock('./api', () => ({ __esModule: true, default: { get: jest.fn() } }));

beforeEach(() => { forget(); api.get.mockReset(); });

test('two parts of a page share one request, and the answer is kept', async () => {
  api.get.mockResolvedValue({ data: [1] });
  const [a, b] = await Promise.all([ask('/x', { q: 1 }), ask('/x', { q: 1 })]);
  expect(a).toBe(b);
  expect(api.get).toHaveBeenCalledTimes(1);
  expect(peek('/x', { q: 1 })).toEqual([1]);
  expect(peek('/x', { q: 2 })).toBeUndefined();
});

test('a lost request is not remembered as an answer, and the next try asks again', async () => {
  api.get.mockRejectedValueOnce(new Error('timeout')).mockResolvedValueOnce({ data: 'ok' });
  await expect(ask('/x')).rejects.toThrow('timeout');
  await expect(ask('/x')).resolves.toBe('ok');
});

test('nothing of the last person stays, not even an answer still on its way', async () => {
  let answer;
  api.get.mockReturnValue(new Promise((r) => { answer = r; }));
  keep('/me', {}, 'first person');
  const late = ask('/other');
  forget();
  answer({ data: 'late' });
  await late;
  expect(peek('/me', {})).toBeUndefined();
  expect(peek('/other')).toBeUndefined();
});

test('after saving, an older answer does not overwrite the new one', async () => {
  let old;
  api.get.mockReturnValueOnce(new Promise((r) => { old = r; })).mockResolvedValueOnce({ data: 'new' });
  const first = ask('/x');
  await ask('/x', {}, { again: true });
  old({ data: 'old' });
  await first;
  expect(peek('/x')).toBe('new');
});
