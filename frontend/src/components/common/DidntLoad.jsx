import React from 'react';

/** Said instead of endless grey blocks. The page also keeps trying by itself. */
export default function DidntLoad({ what = 'This page', onRetry, className = '' }) {
  return (
    <div role="alert" className={`border border-line rounded-2xl p-6 md:p-12 ${className}`}>
      <p className="t-sub">{what} didn't load</p>
      <p className="text-soft t-body mt-4 mb-6 max-w-[32rem]">The connection is slow right now. We keep trying, or you can try yourself.</p>
      <button type="button" onClick={onRetry} className="btn px-6 py-4 rounded-xl t-body font-semibold">Try again</button>
    </div>
  );
}
