import type { Metadata, Viewport } from 'next';
import type { ReactNode } from 'react';
import '@fontsource-variable/anek-malayalam/wdth.css';
import '@fontsource-variable/baloo-chettan-2/wght.css';
import './globals.css';
import { AppShell } from '@/components/AppShell';

export const metadata: Metadata = {
  title: 'LunaCare',
  description: 'Private planner',
  referrer: 'no-referrer',
  icons: { icon: '/icons/icon.svg', apple: '/icons/apple-touch-icon.png' },
};

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
  viewportFit: 'cover',
  themeColor: [
    { media: '(prefers-color-scheme: light)', color: '#FFF0F5' },
    { media: '(prefers-color-scheme: dark)', color: '#241019' },
  ],
};

/* Applies theme, language and discreet mode before first paint. */
const prePaint = `try{var u=JSON.parse(localStorage.getItem('thinkal.ui')||'{}'),d=document.documentElement;
if(u.theme==='light'||u.theme==='dark')d.dataset.theme=u.theme;
if(u.lang==='ml')d.lang='ml';if(u.discreet)d.dataset.discreet=''}catch(e){}`;

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: prePaint }} />
      </head>
      <body>
        <AppShell>{children}</AppShell>
      </body>
    </html>
  );
}
