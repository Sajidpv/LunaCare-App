/* The optional doctor-summary extras for visits, pregnancy and the ASHA log. Records only. */
import { pregnancyProgress } from './cycle/pregnancy';
import type { AppData, ISODate, Profile } from './types';
import { asksFor, newestFirst, nextVisit, openTests } from './visits';

export interface CareOptions {
  visits: boolean;
  preg: boolean;
  moves: boolean;
  asha: boolean;
  /** Visits she removed from the preview. */
  hidden: string[];
}

export const NO_CARE: CareOptions = { visits: false, preg: false, moves: false, asha: false, hidden: [] };

export function careSummary(data: AppData, profile: Profile, today: ISODate, options: CareOptions) {
  const mine = <T extends { profileId: string }>(rows: T[]) => rows.filter((r) => r.profileId === profile.id);
  const visits = newestFirst(mine(data.visits)).filter((v) => !options.hidden.includes(v.id)).slice(0, 5);
  const progress = profile.pregnancy ? pregnancyProgress(profile.pregnancy, today) : null;
  const preg = options.preg && profile.stage === 'pregnant' && progress?.valid
    ? {
        progress,
        basis: profile.pregnancy!.basis,
        checks: mine(data.plans).filter((p) => p.slot && p.done && p.start >= progress.lmp).sort((a, b) => a.start.localeCompare(b.start)),
        bleeding: mine(data.logs)
          .filter((l) => l.date >= progress.lmp && l.date <= today && ((l.flow && l.flow !== 'none') || !!l.pain || l.soaking))
          .sort((a, b) => a.date.localeCompare(b.date)),
        moves: options.moves
          ? mine(data.movements).filter((m) => m.date >= progress.lmp).sort((a, b) => a.date.localeCompare(b.date) || a.time.localeCompare(b.time))
          : [],
      }
    : null;
  return {
    visits: options.visits
      ? {
          list: visits,
          tests: visits.flatMap((v) => openTests(v).map((x) => x.name)),
          next: nextVisit(data, profile.id, today)?.start,
          asks: asksFor(data, profile.id, 'doctor').filter((a) => !a.done).map((a) => a.text),
        }
      : null,
    preg,
    asha: options.asha ? newestFirst(mine(data.ashaLog)) : [],
  };
}
