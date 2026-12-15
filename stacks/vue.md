# STACK: vue - Vue / Nuxt

## KEY: frontend
- Vue 3 Composition API + `<script setup lang="ts">`; tekrar kullanılan mantık composable (`useXxx`).
- Global durum Pinia; sunucu durumu TanStack Query veya Nuxt `useFetch`/`useAsyncData`.
- Dinleyici ve zamanlayıcılar `onUnmounted` içinde temizlenir; `v-for` ile `:key` zorunlu, aynı elemanda `v-if` yok.
- Formlar VeeValidate + zod (veya projedeki eşdeğeri).
- İncele: `package.json` (vue, nuxt, vite), `nuxt.config`/`vite.config`, `src/` veya `pages/`.

## KEY: uiux
- Token'lar CSS değişkeni veya Tailwind teması; UI kütüphanesi (Vuetify, PrimeVue, Nuxt UI) varsa onun tema sistemi.

## KEY: qa
- Vitest + Vue Test Utils/Testing Library; E2E Playwright. Komut: `npm test`.

## KEY: devops
- `npm run build`, `npm run lint`; Nuxt SSR için Node sunucu imajı, SPA için statik barındırma.

## KEY: security
- `v-html` yalnızca temizlenmiş içerikle.
