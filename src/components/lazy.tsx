'use client';

/* Sheets and settings views are downloaded when first opened, to keep the first load small. */
import { lazy, Suspense, type ComponentType } from 'react';
import { Strings } from '@/i18n';

function onDemand<P extends object>(load: () => Promise<ComponentType<P>>) {
  const Inner = lazy(async () => ({ default: await load() })) as unknown as ComponentType<P>;
  return function OnDemand(props: P) {
    return (
      <Suspense fallback={null}>
        <Inner {...props} />
      </Suspense>
    );
  };
}

/* The PIN words are only downloaded with the screens that use them. */
function withLockWords<P extends object>(Inner: ComponentType<P>) {
  return function WithLockWords(props: P) {
    return <Strings need={['lock']}><Inner {...props} /></Strings>;
  };
}

export const FirstPeriod = onDemand(() => import('./FirstPeriod').then((m) => m.FirstPeriod));
export const LogSheet = onDemand(() => import('./LogSheet').then((m) => m.LogSheet));
export const PeriodSheet = onDemand(() => import('./PeriodSheet').then((m) => m.PeriodSheet));
export const ProfileSheet = onDemand(() => import('./ProfileSheet').then((m) => m.ProfileSheet));
export const EntrySheet = onDemand(() => import('./EntrySheet').then((m) => m.EntrySheet));
export const PresetSheet = onDemand(() => import('./PresetSheet').then((m) => m.PresetSheet));
export const LockScreen = withLockWords(onDemand(() => import('./LockScreen').then((m) => m.LockScreen)));
export const PregnancyHome = onDemand(() => import('./preg/Home').then((m) => m.default));
export const StopSheet = onDemand(() => import('./preg/StopSheets').then((m) => m.StopSheet));
export const LossSheet = onDemand(() => import('./preg/StopSheets').then((m) => m.LossSheet));
export const PregSettings = onDemand(() => import('./preg/Settings').then((m) => m.PregSettings));
export const CheckIn = onDemand(() => import('./CheckIn').then((m) => m.CheckIn));
export const Outlook = onDemand(() => import('./Outlook').then((m) => m.Outlook));
export const Health = onDemand(() => import('./Health').then((m) => m.Health));
export const Insights = onDemand(() => import('./Insights').then((m) => m.Insights));
export const CupCard = onDemand(() => import('./prod/CupCard').then((m) => m.CupCard));
export const ProductStatus = onDemand(() => import('./prod/Status').then((m) => m.ProductStatus));
export const ChangeSheet = onDemand(() => import('./prod/ChangeSheet').then((m) => m.ChangeSheet));
export const KitProducts = onDemand(() => import('./prod/KitProducts').then((m) => m.KitProducts));
export const SettingsProducts = onDemand(() => import('./prod/KitProducts').then((m) => m.SettingsProducts));
export const ModeSettings = onDemand(() => import('./mode/Settings').then((m) => m.ModeSettings));
export const PeriToday = onDemand(() => import('./mode/PeriToday').then((m) => m.PeriToday));
export const Changes = onDemand(() => import('./mode/Changes').then((m) => m.Changes));
export const Basal = onDemand(() => import('./mode/Basal').then((m) => m.Basal));
export const PackFields = onDemand(() => import('./mode/Pack').then((m) => m.PackFields));
export const PackDay = onDemand(() => import('./mode/Pack').then((m) => m.PackDay));
export const PackNotices = onDemand(() => import('./mode/Pack').then((m) => m.PackNotices));
export const ExportAgain = onDemand(() => import('./mode/Pack').then((m) => m.ExportAgain));
export const ProductChart = onDemand(() => import('./prod/ProductChart').then((m) => m.ProductChart));
export const CheckInSheet = onDemand(() => import('./CheckInSheet').then((m) => m.CheckInSheet));
export const QuickSheet = onDemand(() => import('./CheckInSheet').then((m) => m.QuickSheet));
export const MethodToday = onDemand(() => import('./contra/Today').then((m) => m.MethodToday));
export const SexSettings = onDemand(() => import('./contra/Settings').then((m) => m.SexSettings));
export const PinAskSheet = onDemand(() => import('./contra/Settings').then((m) => m.PinAskSheet));
export const PackMethod = onDemand(() => import('./contra/Settings').then((m) => m.PackMethod));
export const MethodPage = onDemand(() => import('./contra/Page').then((m) => m.MethodPage));
export const Ring = onDemand(() => import('./Ring').then((m) => m.Ring));
export const Reminders = onDemand(() => import('./Reminders').then((m) => m.Reminders));
export const MakeBackup = withLockWords(onDemand(() => import('./Backup').then((m) => m.MakeBackup)));
export const RestoreBackup = withLockWords(onDemand(() => import('./Backup').then((m) => m.RestoreBackup)));
export const InstallHelp = onDemand(() => import('./InstallHelp').then((m) => m.InstallHelp));
export const PinSettings = withLockWords(onDemand(() => import('./PinSettings').then((m) => m.PinSettings)));
export const CycleHome = onDemand(() => import('./CycleHome').then((m) => m.CycleHome));
export const LineChart = onDemand(() => import('./LineChart').then((m) => m.LineChart));
export const OptInSheet = onDemand(() => import('./OptIn').then((m) => m.OptInSheet));
