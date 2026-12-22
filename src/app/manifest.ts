import type { MetadataRoute } from 'next';

export const dynamic = 'force-static';

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: 'LunaCare',
    short_name: 'LunaCare',
    description: 'Private planner',
    id: '/',
    start_url: '/',
    scope: '/',
    display: 'standalone',
    theme_color: '#FFF0F5',
    background_color: '#FFF0F5',
    icons: [
      { src: '/icons/icon-192.png', sizes: '192x192', type: 'image/png' },
      { src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' },
      { src: '/icons/maskable-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
    ],
  };
}
