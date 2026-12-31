import { formatPlanForWhatsApp, lessonLink } from './SessionPlanOutput';

jest.mock('react-router-dom', () => ({ useNavigate: () => () => {} }), { virtual: true });

const plan = drill => ({ session_title: 'T', intensity_level: 'Low', blocks: [{ name: 'B', duration_min: 5, drills: [drill] }] });

test('a skating drill is shared with its sets and its lesson', () => {
    const msg = formatPlanForWhatsApp(plan({ name: 'Boot taps', duration_min: 6, sets: 3, work: '8 pushes each leg', rest: '45 seconds', lesson: 'taps' }));
    expect(msg).toContain('3 x 8 pushes each leg, rest 45 seconds');
    expect(msg).toContain(lessonLink('taps'));
});

test('any other drill is shared as before', () => {
    const msg = formatPlanForWhatsApp(plan({ name: 'Rondo', duration_min: 10 }));
    expect(msg).toContain('• Rondo (10 min)');
    expect(msg).not.toContain('undefined');
});
