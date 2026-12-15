# STACK: svelte - Svelte / SvelteKit

## KEY: frontend
- Svelte 5 runes (`$state`, `$derived`, `$effect`); `$effect` içindeki abonelikler dönüş fonksiyonuyla temizlenir.
- SvelteKit: veri `+page.server.ts`/`load` içinde, form işlemleri form actions ile; paylaşılan durum store veya `.svelte.ts` modülü.
- İncele: `svelte.config.js`, `src/routes/`, `package.json`.

## KEY: uiux
- Token'lar CSS değişkeni veya Tailwind teması; bileşen stilleri kapsamlı (scoped) `<style>`.

## KEY: qa
- Vitest + Svelte Testing Library; E2E Playwright.

## KEY: devops
- `npm run build`, `npm run check`; adapter (node/static/vercel) hedefe göre.

## KEY: security
- `{@html}` yalnızca temizlenmiş içerikle.
