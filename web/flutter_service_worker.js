'use strict';

/**
 * SOUL PWA Service Worker
 * Version: 2024.02.10.01
 * 
 * Optimized for iOS PWA Cold Start Updates.
 */

const CACHE_NAME = 'soul-pwa-v2024.02.10.01';

// We explicitly NOT cache version.json to ensure the app can always see the server version
const EXCLUDED_FROM_CACHE = [
    'version.json',
    'flutter_service_worker.js'
];

self.addEventListener('install', (event) => {
    // skipWaiting() forces the waiting service worker to become the active service worker.
    self.skipWaiting();
    console.log('[ServiceWorker] Install: skipWaiting() called');
});

self.addEventListener('activate', (event) => {
    // Deletes all caches that don't match the current CACHE_NAME
    event.waitUntil(
        caches.keys().then((cacheNames) => {
            return Promise.all(
                cacheNames.map((cacheName) => {
                    if (cacheName !== CACHE_NAME) {
                        console.log('[ServiceWorker] Deleting old cache:', cacheName);
                        return caches.delete(cacheName);
                    }
                })
            );
        }).then(() => {
            // clients.claim() allows the service worker to take control of the page immediately.
            return self.clients.claim();
        })
    );
    console.log('[ServiceWorker] Activate: clients.claim() called');
});

self.addEventListener('fetch', (event) => {
    if (event.request.method !== 'GET') return;

    const url = new URL(event.request.url);

    // Check if the request is for version.json or the service worker itself
    const isExcluded = EXCLUDED_FROM_CACHE.some(path => url.pathname.endsWith(path));

    if (isExcluded) {
        // Network first, no-store for version checking
        event.respondWith(
            fetch(event.request, { cache: 'no-store' }).catch(() => {
                return caches.match(event.request);
            })
        );
        return;
    }

    // Standard Cache-First for other assets (Flutter handles hashing for its own assets)
    event.respondWith(
        caches.match(event.request).then((response) => {
            return response || fetch(event.request).then((networkResponse) => {
                return caches.open(CACHE_NAME).then((cache) => {
                    // Only cache successful GET requests
                    if (networkResponse.status === 200) {
                        cache.put(event.request, networkResponse.clone());
                    }
                    return networkResponse;
                });
            });
        })
    );
});
