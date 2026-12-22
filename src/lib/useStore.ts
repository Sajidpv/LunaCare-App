'use client';

import { useEffect, useSyncExternalStore } from 'react';
import { createStore, type State, type Store } from './store';
import { DEFAULT_PREFS, emptyData } from './types';

/** What the server renders: a neutral shell, so hydration never mismatches. */
const SERVER_STATE: State = {
  status: 'loading', prefs: DEFAULT_PREFS, data: emptyData(), pinEnabled: false, saveError: false,
};

let instance: Store | undefined;
let opened = false;

export const getStore = () => (instance ??= createStore());

export function useStore(): State {
  const state = useSyncExternalStore(
    (l) => getStore().subscribe(l),
    () => getStore().getSnapshot(),
    () => SERVER_STATE,
  );
  useEffect(() => {
    if (opened) return;
    opened = true;
    void getStore().open();
  }, []);
  return state;
}
