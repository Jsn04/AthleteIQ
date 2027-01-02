// Every colour name on the site leads to the few colours in src/look.css.
const own = (name) => `rgb(var(--${name}) / <alpha-value>)`;
const shades = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950];
const all = (pick) => Object.fromEntries(shades.map((n) => [n, pick(n)]));
// Train, go easier, rest. From 600 on they sit behind light words, so they are darker.
const means = (name, dark) => all((n) => (n < 600 ? own(name) : `rgb(${dark} / <alpha-value>)`));
const go = means('go', '4 112 79');
const easy = means('easy', '154 72 4');
const rest = means('rest', '190 18 60');
const soft = all(() => own('soft'));
// The accent fills and outlines. Words that used it are plain now.
const accent = all(() => own('accent'));

module.exports = {
  // A tap leaves no hover colour behind on a touch screen.
  future: { hoverOnlyWhenSupported: true },
  content: [
    "./src/**/*.{js,jsx,ts,tsx}",
  ],
  theme: {
    extend: {
      colors: {
        ...Object.fromEntries(['paper', 'ink', 'soft', 'line', 'edge', 'accent', 'deep', 'on', 'go', 'easy', 'rest'].map((n) => [n, own(n)])),
        white: own('on'),
        black: own('paper'),
        gray: all((n) => own(n <= 200 ? 'ink' : n <= 500 ? 'soft' : n === 600 ? 'edge' : n === 700 ? 'line' : 'paper')),
        indigo: accent,
        emerald: go, green: go, teal: go,
        amber: easy, yellow: easy, orange: easy,
        rose: rest, red: rest,
        blue: soft, sky: soft, cyan: soft, purple: soft, violet: soft,
      },
      textColor: { indigo: all(() => own('ink')) },
      fontWeight: { medium: '600', bold: '600', extrabold: '600', black: '600' },
      boxShadow: { sm: 'none', DEFAULT: 'none', md: 'none', lg: 'none', xl: 'none', '2xl': 'none' },
    },
  },
  plugins: [],
}
