/** A calendar day, 'YYYY-MM-DD', with no timezone. */
export type ISODate = string;
export const PRODUCTS = ['pad', 'cup', 'tampon', 'cloth', 'underwear'] as const;
export type ProductId = (typeof PRODUCTS)[number];
export interface Products {
  /** More than one allowed; [] = prefers not to say. */
  using: ProductId[];
  /** Asked only when there is no birth year. */
  adult?: boolean;
  /** Absent = no reminder; whole hours. */
  remindH?: Partial<Record<ProductId, number>>;
  /** Kit item ids. */
  supply?: Partial<Record<'pad' | 'tampon', string>>;
  cup?: { startedOn?: ISODate; boiledOn?: ISODate; replaceOn?: ISODate; askAmount?: boolean };
  washable?: Partial<Record<'cloth' | 'underwear', { replaceOn?: ISODate }>>;
}
export const MUCUS = ['dry', 'sticky', 'thick', 'wet', 'stretchy'] as const;
export type Mucus = (typeof MUCUS)[number];
export type Stage = 'cycling' | 'firstPeriods' | 'pregnant';

export const RELATIONS = ['me', 'daughter', 'wife', 'mother', 'sister', 'other'] as const;
export type Relation = (typeof RELATIONS)[number];

export const READY = ['bag', 'pad', 'tell'] as const;
export type ReadyId = (typeof READY)[number];

/** What a parent has noticed before a first period. Every field can be left out. */
export interface Puberty {
  breast?: string; // 'YYYY-MM' breast development started
  discharge?: string; // 'YYYY-MM' white discharge first noticed
  hair?: boolean; // pubic or underarm hair
  spurt?: boolean; // height growth spurt
  motherAge?: number; // mother's age at her first period
  ready?: ReadyId[]; // preparation checklist
}

export const METHODS = [
  'none', 'withdrawal', 'condom', 'pillCombined', 'pillPop', 'pillUnsure', 'chhaya', 'injection', 'implant',
  'ius', 'copper', 'patch', 'ring', 'sterilF', 'sterilM', 'fertilityAware', 'lam', 'other',
] as const;
export type MethodId = (typeof METHODS)[number];
export const KINDS_OF_METHOD = { injection: ['antara'], copper: ['cu380a', 'cu375'] } as const;

/** One stretch of one main method (SPEC-CONTRA §7). */
export interface MethodUse {
  id: string;
  method: MethodId;
  start: ISODate;
  end?: ISODate;
  kind?: 'antara' | 'cu380a' | 'cu375';
  shots?: ISODate[];
  due?: ISODate;
  replaceBy?: ISODate;
  afterBirth?: boolean;
  birth?: ISODate;
  /** A doctor confirmed the sterilisation or the semen test. */
  confirmed?: ISODate;
  /** The check-up was done; for breastfeeding, the day a condition stopped holding. */
  checked?: ISODate;
  /** Remind her to check the strings after each period. */
  strings?: boolean;
  /** Kit pill items. */
  itemIds?: string[];
}

export interface Contra {
  uses: MethodUse[];
  show: boolean;
  adult?: boolean;
  trying?: boolean;
  onCalendar?: boolean;
}

export const EFFECTS = [
  'strings', 'cameOut', 'site', 'smellyDischarge', 'fever', 'bleedAfterSex', 'lowDrive', 'weightUp',
] as const;
export type EffectId = (typeof EFFECTS)[number];

export interface Profile {
  id: string;
  name: string;
  createdAt: string;
  stage: Stage;
  typicalCycle?: number; // 15–90
  typicalPeriod?: number; // 1–14
  alwaysUseTypical: boolean;
  hormonal: boolean;
  showFertile: boolean;
  showIntimacy: boolean;
  /** What she uses on period days. */
  products?: Products;
  /** Perimenopause notes. A setting, not a stage. `confirmedGap` is the bleeding date she confirmed. */
  peri?: { on: boolean; since: ISODate; confirmedGap?: ISODate };
  bodyNotes?: { mucus: boolean; basal: boolean };
  /** Symptoms she added in her own words. */
  customSymptoms?: string[];
  birthDay?: number;
  pregnancy?: { basis: 'lmp' | 'dueDate'; date: ISODate; startedOn: ISODate };
  pastPregnancies: { from: ISODate; to: ISODate }[]; // breaks cycle calculations
  dismissed: Record<string, string>; // noticeId -> data signature
  /** Absent = module off, age unknown. */
  bodySigns?: {
    enabled: boolean;
    adult?: boolean;
    told?: 'yes' | 'no' | 'skip';
    track: SignId[];
    showWeight: boolean;
    showWaist: boolean;
    hideFood: boolean;
    level: 'beginner' | 'regular';
  };
  daily?: { hidden: boolean; presetOffered: boolean };
  relation?: Relation;
  birthYear?: number;
  birthMonth?: number; // 1–12
  puberty?: Puberty;
  /** Pregnancy pages; absent = all shown. Kept when pregnancy mode stops. */
  pregView?: PregView;
  birthPlan?: string[]; // ticked birth-list ids
  contra?: Contra;
}

export interface PregView { baby: boolean; sizes: boolean; food: boolean; week: boolean }
export const PREG_VIEW: PregView = { baby: true, sizes: true, food: true, week: true };

export const SIGNS = ['acne', 'hairGrowth', 'hairThinning', 'skinPatches'] as const;
export type SignId = (typeof SIGNS)[number];
export type Level = 0 | 1 | 2;

export const MEAL_HABITS = ['regular', 'vegetables', 'protein', 'water'] as const;
export type MealHabit = (typeof MEAL_HABITS)[number];

export interface CheckIn {
  id: string;
  profileId: string;
  weekStart: ISODate; // always a Monday; one per profile + week
  signs: Partial<Record<SignId, Level>>;
  sleepy?: Level;
  meals: MealHabit[];
  otherMin?: number;
  strengthDays?: number;
  waistCm?: number;
}

export const ROUTINE_KINDS = [
  'water', 'meal', 'exercise', 'rest', 'sleep', 'change', 'care', 'custom',
] as const;
export type RoutineKind = (typeof ROUTINE_KINDS)[number];

export interface RoutineItem {
  id: string;
  profileId: string;
  kind: RoutineKind;
  name?: string; // overrides the built-in label
  repeat: boolean;
  show: 'daily' | 'period' | number[]; // number[] = weekdays, 0 = Sunday
  order: number;
  supplyId?: string;
  archived?: boolean; // archived, so history keeps names
}

export const MEALS = ['breakfast', 'lunch', 'snack', 'dinner'] as const;
export type MealId = (typeof MEALS)[number];

export interface RoutineTick {
  id: string;
  profileId: string;
  itemId: string;
  date: ISODate;
  time: string; // local 'HH:MM', never a UTC timestamp
  minutes?: number;
  meal?: MealId;
  note?: string;
  /** This tick took one from the linked supply, so undo must give it back. */
  used?: boolean;
  /** Absent on older ticks: the product is unknown and never guessed. */
  product?: ProductId;
  /** The stock item it was taken from, so undo returns it there. */
  supplyId?: string;
  /** Taken out and nothing put in. */
  out?: boolean;
  /** Cup only, 0–100. */
  amountMl?: number;
}

/** A medicine dose taken. `time` = scheduled, `at` = actual 'HH:MM'. */
export interface Dose {
  itemId: string;
  time: string;
  at?: string;
  used?: boolean;
  /** She marked it as not taken; `at` is when she did. */
  skipped?: boolean;
}

export interface Period {
  id: string;
  profileId: string;
  start: ISODate;
  end?: ISODate;
  bleedThrough?: ISODate; // last day confirmed by "Still bleeding"
  excludeCycle?: boolean; // leave the cycle starting here out of estimates
}

export const FLOWS = ['none', 'spotting', 'light', 'medium', 'heavy'] as const;
export type Flow = (typeof FLOWS)[number];

export const SYMPTOMS = [
  'cramps', 'headache', 'backPain', 'bloating', 'breastTenderness', 'nausea',
  'acne', 'tiredness', 'diarrhoea', 'constipation', 'dischargeChange', 'cravings',
  'legPain', 'poorSleep', 'dizziness',
  'pelvicPain', 'jointPain', 'muscleAches', 'appetiteChange', 'brainFog', 'hotFlush', 'nightSweats',
  'palpitations', 'greasyHair', 'drySkin', 'hairThinning', 'vaginalDryness', 'itching', 'painPeeing',
  'peeOften', 'urineLeak', 'painfulSex',
] as const;
export type SymptomId = (typeof SYMPTOMS)[number];

export const MOODS = ['calm', 'happy', 'low', 'irritable', 'anxious', 'tired'] as const;
export type MoodId = (typeof MOODS)[number];

export interface DayLog {
  id: string;
  profileId: string;
  date: ISODate;
  flow?: Flow;
  soaking?: boolean;
  pain?: 0 | 1 | 2 | 3;
  symptoms: SymptomId[];
  moods: MoodId[];
  sleepH?: number;
  tempC?: number;
  weightKg?: number;
  intimacy?: 'protected' | 'unprotected';
  /** Detail beside `intimacy`; no count is kept. */
  sex?: { by?: ('condom' | 'method')[]; broke?: boolean };
  /** Emergency contraception used that day. */
  ec?: 'pill' | 'iud';
  effects?: EffectId[];
  leave?: 'half' | 'full';
  note?: string;
  /** 1 low, 2 ok, 3 high. */
  energy?: 1 | 2 | 3;
  /** Her own symptoms noted that day. */
  custom?: string[];
  mucus?: Mucus;
  /** `tempC` was taken on waking. */
  basal?: boolean;
  doses: Dose[];
} // one DayLog per profile+date

export interface KitItem {
  id: string;
  profileId: string;
  kind: 'medicine' | 'supply';
  name: string;
  dose?: string;
  times: string[];
  when?: 'daily' | 'period' | 'weekdays' | 'interval' | 'asNeeded' | 'pack';
  /** Pill pack; needs `start`. A pack is 28 days. */
  pack?: { type: '21' | '28' | 'continuous'; inactive?: 0 | 2 | 4 | 7 };
  days?: number[]; // weekdays, 0 = Sunday
  every?: number; // every N days, from `start`
  start?: ISODate;
  end?: ISODate;
  food?: 'before' | 'after';
  for?: 'pregnancy' | 'pcos' | 'period' | 'other' | 'contraception';
  forText?: string;
  prescriber?: string;
  stock?: number;
  lowAt?: number;
  archived?: boolean;
}

export interface Purchase {
  id: string;
  profileId: string;
  date: ISODate;
  label: string;
  paise: number;
}

export interface Plan {
  id: string;
  profileId: string;
  title: string;
  start: ISODate;
  end: ISODate;
  kind: 'plan' | 'appointment';
  /** A family event: checked against every profile, not only its own. */
  family?: boolean;
  /** Which pregnancy check-up this date is for. */
  slot?: 'v1' | 'v2' | 'v3' | 'v4' | 'scan' | 'sugar';
  done?: boolean;
}

export interface MovementNote {
  id: string;
  profileId: string;
  date: ISODate;
  time: string; // local 'HH:MM'
  minutes: number;
  taps: number;
  note?: string;
}

/** Start and end in epoch ms: gaps must survive midnight. */
export interface TighteningRow { s: number; e?: number }

export interface TighteningRun {
  id: string;
  profileId: string;
  date: ISODate;
  rows: TighteningRow[];
  /** The strongest alert shown in this session, so that it never clears itself. */
  alert?: 'long' | 'six' | 'five';
}

export const CONTACT_ROLES = ['asha', 'jphn', 'centre', 'hospital', 'doctor', 'ambulance', 'other'] as const;

export interface Contact {
  id: string;
  profileId: string;
  name: string;
  phone?: string;
  place?: string;
  note?: string;
  role: (typeof CONTACT_ROLES)[number];
}

export interface Visit {
  id: string;
  profileId: string;
  date: ISODate;
  doctor?: string;
  place?: string;
  reason?: string;
  said?: string;
  tests: { name: string; done: boolean; note?: string }[];
  planId?: string;
}

export const ASHA_TYPES = ['told', 'visited', 'call', 'centre'] as const;

export interface AshaEntry {
  id: string;
  profileId: string;
  date: ISODate;
  contactId?: string;
  type: (typeof ASHA_TYPES)[number];
  told?: string;
  advised?: string;
  informed?: boolean;
  planId?: string;
}

export interface AskItem {
  id: string;
  profileId: string;
  list: 'doctor' | 'asha';
  text: string;
  done: boolean;
  order: number;
}

export interface Prefs {
  lang: 'en' | 'ml';
  theme: 'system' | 'light' | 'dark';
  discreet: boolean;
  weekStart: 0 | 1;
  tempUnit: 'C' | 'F';
  autoLockMin: 0 | 1 | 5;
  activeProfileId?: string;
  lastBackupAt?: string;
  /** Today opens the check-in by itself once a day. Absent means on. */
  checkInAuto?: boolean;
  onboarded: boolean;
}

export const DEFAULT_PREFS: Prefs = {
  lang: 'en',
  theme: 'system',
  discreet: false,
  weekStart: 0,
  tempUnit: 'C',
  autoLockMin: 1,
  onboarded: false,
};

export const MAX_PROFILES = 8;

export interface AppData {
  profiles: Profile[];
  periods: Period[];
  logs: DayLog[];
  items: KitItem[];
  purchases: Purchase[];
  plans: Plan[];
  checkins: CheckIn[];
  routines: RoutineItem[];
  ticks: RoutineTick[];
  movements: MovementNote[];
  tightenings: TighteningRun[];
  contacts: Contact[];
  visits: Visit[];
  ashaLog: AshaEntry[];
  asks: AskItem[];
}

export const emptyData = (): AppData => ({
  profiles: [], periods: [], logs: [], items: [], purchases: [], plans: [],
  checkins: [], routines: [], ticks: [],
  movements: [], tightenings: [], contacts: [], visits: [], ashaLog: [], asks: [],
});

/** Profiles saved before the product list had one `product`. "other" is not guessed. */
export function upgradeProfile(p: Profile): Profile {
  const { product, ...rest } = p as Profile & { product?: string };
  if (product === undefined) return p;
  const using: ProductId[] = product === 'both' ? ['pad', 'cup'] : product === 'pad' || product === 'cup' ? [product] : [];
  const dismissed = rest.dismissed.cup ? { ...rest.dismissed, cupCard: 'never' } : rest.dismissed;
  return { ...rest, dismissed, products: rest.products ?? { using } };
}
