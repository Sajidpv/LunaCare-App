import { newId } from './id';
import type { Profile, Stage } from './types';

export const newProfile = (name: string, stage: Stage): Profile => ({
  id: newId(),
  name,
  createdAt: new Date().toISOString(),
  stage,
  alwaysUseTypical: false,
  hormonal: false,
  showFertile: stage === 'cycling',
  showIntimacy: false,
  pastPregnancies: [],
  dismissed: {},
});
