import React from 'react';
import { homeForRole } from '../../homeRoutes';

const main = 'bg-indigo-600 hover:bg-indigo-500 text-white px-6 py-3 rounded-xl font-bold text-sm transition';

/**
 * Catches a page that breaks while drawing. Without it the whole site goes
 * blank and looks stuck. Opening another page clears it.
 */
export default class PageProblem extends React.Component {
  state = { broke: false, where: this.props.where };

  static getDerivedStateFromError() { return { broke: true }; }

  static getDerivedStateFromProps({ where }, state) {
    return where === state.where ? null : { broke: false, where };
  }

  componentDidCatch(err) { console.error('This page broke:', err); }

  render() {
    if (!this.state.broke) return this.props.children;
    return (
      <div className="min-h-screen bg-gray-900 text-white flex items-center justify-center p-6">
        <div className="text-center max-w-sm">
          <h1 className="text-2xl font-black mb-2">This page didn't open</h1>
          <p className="text-gray-400 text-sm mb-6">Something went wrong on our side. Nothing you saved is lost.</p>
          <div className="flex gap-3 justify-center flex-wrap">
            <button type="button" className={main} onClick={() => window.location.reload()}>Try again</button>
            <a href={homeForRole(localStorage.getItem('role'))} className="border border-gray-600 text-gray-300 hover:text-white px-6 py-3 rounded-xl font-bold text-sm transition">Back to start</a>
          </div>
        </div>
      </div>
    );
  }
}
