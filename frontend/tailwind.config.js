// The front page's colours, as named in src/pages/landing/landing.css.
const own = (name) => `rgb(var(--${name}) / <alpha-value>)`;

module.exports = {
  // A tap leaves no hover colour behind on a touch screen.
  future: { hoverOnlyWhenSupported: true },
  content: [
    "./src/**/*.{js,jsx,ts,tsx}",
  ],
  theme: {
    extend: {
      colors: Object.fromEntries(['paper', 'ink', 'soft', 'line', 'accent', 'on', 'go', 'easy', 'rest'].map((n) => [n, own(n)])),
    },
  },
  plugins: [],
}
