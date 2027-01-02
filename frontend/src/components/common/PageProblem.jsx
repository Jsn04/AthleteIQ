import React from 'react';
import { homeForRole } from '../../homeRoutes';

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
      <div className="front app min-h-screen bg-paper text-ink flex items-center justify-center p-6">
        <div className="max-w-md">
          <h1 className="t-title">This page didn't open</h1>
          <p className="text-soft t-body mt-4 mb-6">Something went wrong on our side. Nothing you saved is lost.</p>
          <div className="flex gap-4 flex-wrap">
            <button type="button" className="btn px-6 py-4 rounded-xl t-body font-semibold" onClick={() => window.location.reload()}>Try again</button>
            <a href={homeForRole(localStorage.getItem('role'))} className="border border-line hover:border-soft px-6 py-4 rounded-xl t-body font-semibold">Back to start</a>
          </div>
        </div>
      </div>
    );
  }
}
