import React, { useState, useEffect } from 'react';
import { PAYMENT_REQUIRED_EVENT } from '../../api';
import UpgradeModal from '../../pages/UpgradeModal';

/**
 * Listens for the 402 broadcast from the axios interceptors and turns it into
 * something the user can act on. Coaches get the plan picker; athletes get a
 * plain notice, since they have no way to pay for the academy themselves.
 */
export default function UpgradeGate() {
  const [message, setMessage] = useState(null);

  useEffect(() => {
    const onPaymentRequired = (e) => setMessage(e.detail || 'Your access has expired.');
    window.addEventListener(PAYMENT_REQUIRED_EVENT, onPaymentRequired);
    return () => window.removeEventListener(PAYMENT_REQUIRED_EVENT, onPaymentRequired);
  }, []);

  if (message === null) return null;

  const isCoach = localStorage.getItem('role') === 'coach';
  if (isCoach) return <UpgradeModal onClose={() => setMessage(null)} />;

  return (
    <div
      className="front app pop"
      onClick={() => setMessage(null)}
    >
      <div
        className="max-w-md p-6"
        role="dialog" aria-modal="true" aria-label="Access paused"
        onClick={(e) => e.stopPropagation()}
      >
        <h3 className="t-sub">Access paused</h3>
        <p className="text-soft t-body mt-4 mb-6">{message} Ask your coach to renew the academy's plan.</p>
        <button
          type="button"
          onClick={() => setMessage(null)}
          className="btn w-full py-4 rounded-xl t-body font-semibold"
        >
          Got it
        </button>
      </div>
    </div>
  );
}
