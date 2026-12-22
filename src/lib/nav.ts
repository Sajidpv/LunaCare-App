/*
 * Each history entry made inside the app carries its depth, so Back knows whether there is a
 * page of ours behind this one. A page opened directly goes to its parent instead.
 */
let depth = -1;

const stored = () => (history.state as { lcDepth?: number } | null)?.lcDepth;

/** Call after every change of address. */
export function noteEntry() {
  const own = stored();
  if (typeof own === 'number') depth = own;
  else history.replaceState({ ...history.state, lcDepth: ++depth }, '');
}

export const canGoBack = () => (stored() ?? 0) > 0;

/** A new entry on the same page, for a sub-view. */
export const pushView = (url: string) => history.pushState({ lcDepth: (stored() ?? 0) + 1 }, '', url);
