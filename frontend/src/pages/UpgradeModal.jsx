import React, { useState } from 'react';
import axios from 'axios';
import API_BASE_URL from '../config';
import Close from '../components/common/Close';
import Chips from '../components/checkin/Chips';
import { Go, Problem } from './landing/Form';

// Priced by academy size only. Both tiers get the same features — we charge
// more when an academy is bigger, we don't withhold functionality.
const FEATURES = [
  'Daily athlete check-ins',
  'AI ready to train scores',
  'ACWR injury risk engine',
  'Deception flag analytics',
  'Bulk session logger',
  'AI session planner',
  'Weekly PDF reports',
  'Parent WhatsApp broadcast',
  'Coach ↔ athlete messaging',
  'Mental performance tools',
];

const PLANS = {
  coach: {
    label: 'Coach',
    cap: 'Up to 60 athletes',
    note: 'For a single coach or small academy',
    monthly: { price: '₹2,500', amount: 250000 },
    annual: { price: '₹25,000', amount: 2500000 },
  },
  academy: {
    label: 'Academy',
    cap: 'Up to 250 athletes',
    note: 'For multi-sport academies',
    monthly: { price: '₹4,999', amount: 499900 },
    annual: { price: '₹49,999', amount: 4999900 },
  },
};

export default function UpgradeModal({ onClose }) {
  const academyId = localStorage.getItem('academyId') || '';
  const academyName = localStorage.getItem('academyName') || 'Your Academy';
  const academyEmail = localStorage.getItem('academyEmail') || '';
  const academyPhone = localStorage.getItem('academyPhone') || '';
  const [selected, setSelected] = useState('coach');
  const [cycle, setCycle] = useState('annual');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  const plan = PLANS[selected];
  const price = plan[cycle];
  const period = cycle === 'annual' ? '/year' : '/month';

  const handlePay = async (e) => {
    e.preventDefault();
    if (loading) return;
    setLoading(true);
    setError('');
    try {
      const { data } = await axios.post(`${API_BASE_URL}/payments/create-order`, {
        academy_id: academyId,
        plan: selected,
        cycle,
      });

      const options = {
        key: data.key_id,
        amount: data.amount,
        currency: 'INR',
        name: 'AthleteIQ',
        description: data.plan_name,
        order_id: data.order_id,
        prefill: {
          name: academyName,
          email: academyEmail,
          contact: academyPhone,
        },
        method: {
          card: true,
          netbanking: true,
          wallet: true,
          upi: true,
          emi: true,
        },
        config: {
          display: {
            preferences: { show_default_blocks: true },
          },
        },
        notes: { academy_id: academyId, plan: selected, cycle },
        theme: { color: '#4F46E5' },
        handler: async (response) => {
          try {
            await axios.post(`${API_BASE_URL}/payments/verify`, {
              razorpay_order_id: response.razorpay_order_id,
              razorpay_payment_id: response.razorpay_payment_id,
              razorpay_signature: response.razorpay_signature,
              academy_id: academyId,
              plan: selected,
              cycle,
            });
            localStorage.setItem('plan', 'paid');
            window.location.reload();
          } catch {
            setError('Payment verification failed. Contact support.');
          }
        },
      };

      const rzp = new window.Razorpay(options);
      rzp.open();
    } catch {
      setError('Could not initiate payment. Please try again.');
    } finally {
      setLoading(false);
    }
  };

  const CYCLES = { Monthly: 'monthly', 'Annual, 2 months free': 'annual' };
  const pick = (change) => { setError(''); change(); };

  return (
    <div className="pop front">
      <form className="max-w-2xl p-6 text-ink" role="dialog" aria-modal="true" aria-label="Choose your plan" onSubmit={handlePay}>
        <div className="flex justify-between items-start gap-4 mb-6">
          <div>
            <h2 className="t-sub">Choose your plan</h2>
            <p className="text-soft mt-1">Every feature on both plans. Pick the one that fits your size.</p>
          </div>
          {onClose && <Close onClick={onClose} />}
        </div>

        <Chips label="How often you pay" options={Object.keys(CYCLES)} picked={[Object.keys(CYCLES).find(k => CYCLES[k] === cycle)]} onToggle={(k) => pick(() => setCycle(CYCLES[k]))} />

        <div className="grid sm:grid-cols-2 gap-4 mt-6" role="group" aria-label="Plan">
          {Object.entries(PLANS).map(([key, p]) => (
            <button key={key} type="button" aria-pressed={selected === key} onClick={() => pick(() => setSelected(key))}
              className={`text-left rounded-2xl border p-4 sm:p-6 ${selected === key ? 'border-ink' : 'border-line hover:border-soft'}`}>
              <span className="flex justify-between items-center font-semibold">{p.label}
                <span aria-hidden="true" className={`w-5 h-5 rounded-full border ${selected === key ? 'border-accent bg-accent ring-4 ring-inset ring-on' : 'border-edge'}`} />
              </span>
              <span className="block t-sub tabular-nums mt-4">{p[cycle].price}</span>
              <span className="block text-soft t-label">{cycle === 'annual' ? 'a year, billed once a year' : 'a month, billed monthly'}</span>
              <span className="block t-label font-semibold mt-4">{p.cap}</span>
              <span className="block text-soft t-label">{p.note}</span>
            </button>
          ))}
        </div>

        <ul className="grid sm:grid-cols-2 gap-x-6 gap-y-1 mt-6 t-label">
          {FEATURES.map(f => <li key={f}>{f}</li>)}
        </ul>

        <div className="mt-6 space-y-4">
          <Problem>{error}</Problem>
          <Go state={loading ? 'busy' : error ? 'failed' : 'idle'} busy="Opening payment...">{`Get ${plan.label}, ${price.price}${period}`}</Go>
        </div>
        <p className="text-soft t-label mt-4">Secured by Razorpay. UPI, Cards, Netbanking, EMI</p>
        <p className="text-soft t-label">
          More than 250 athletes?{' '}
          <a href="mailto:jineshnanal04@gmail.com?subject=AthleteIQ%20Institution%20plan" className="text-ink font-semibold underline underline-offset-4 hover:text-soft">Talk to us about Institution</a>
        </p>
        {onClose && <button type="button" onClick={onClose} className="w-full min-h-[44px] mt-2 text-soft hover:text-ink t-label font-semibold">Maybe later</button>}
      </form>
    </div>
  );
}
