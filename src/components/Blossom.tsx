/*
 * The app's one motif, drawn by hand for it: five uneven petals. Decorative only, used
 * sparingly, and hidden in discreet mode (globals.css).
 */
const PETAL = 'M24 22C18 19 14 11 18 6C20 3.5 22.8 4.6 24 7C25.6 4.2 29 3.6 30.8 6.6C33.6 11.6 30 19 24 22Z';
// Small differences in angle and size keep it from looking stamped.
const TURNS: [number, number][] = [[-3, 1], [70, 0.93], [146, 0.98], [214, 0.92], [289, 0.96]];

export function Blossom({ size = 32, className }: { size?: number; className?: string }) {
  return (
    <svg className={className} data-blossom width={size} height={size} viewBox="0 0 48 48" aria-hidden focusable="false">
      {TURNS.map(([angle, scale]) => (
        <path key={angle} d={PETAL} fill="var(--petal)" stroke="var(--primary)" strokeWidth={1.6} strokeLinejoin="round"
          transform={`rotate(${angle} 24 24) translate(24 24) scale(${scale}) translate(-24 -24)`} />
      ))}
      <path d="M21 23.5c.5-2.6 4-3.4 5.6-1.4 1.6 2.1.2 5-2.5 5.1-2.2.1-3.4-1.7-3.1-3.7Z" fill="var(--primary)" />
    </svg>
  );
}
