import React from 'react';

/** Said instead of endless grey blocks. The page also keeps trying by itself. */
export default function DidntLoad({ what = 'This page', onRetry, className = '' }) {
  return (
    <div role="alert" className={`bg-gray-800 border border-gray-700 rounded-2xl p-10 text-center ${className}`}>
      <p className="text-white font-black text-lg mb-1">{what} didn't load</p>
      <p className="text-gray-400 text-sm mb-5">The connection is slow right now. We keep trying, or you can try yourself.</p>
      <button type="button" onClick={onRetry} className="bg-indigo-600 hover:bg-indigo-500 text-white px-6 py-2.5 rounded-xl font-bold text-sm transition">Try again</button>
    </div>
  );
}
