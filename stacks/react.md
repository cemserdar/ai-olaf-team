# STACK: react - React / Next.js

## KEY: frontend
- Fonksiyonel bileşen + hook; `useEffect` içindeki dinleyici, zamanlayıcı ve abonelikler cleanup fonksiyonunda iptal edilir.
- Sunucu durumu TanStack Query/SWR, istemci durumu yerel state veya Zustand/Redux Toolkit (projede hangisi varsa); props drilling yerine bağlam/store.
- Formlar React Hook Form + zod (veya projedeki eşdeğeri); listelerde kararlı `key`.
- Next.js: App Router'da varsayılan Server Component; `"use client"` yalnızca etkileşim gereken yaprak bileşenlerde; veri çekme sunucuda.
- Gereksiz render için `memo`/`useMemo`/`useCallback` yalnızca ölçülen sıcak noktada.
- İncele: `package.json` (react, next, vite), router yapısı, `src/` klasörleri, stil yaklaşımı.

## KEY: uiux
- Token'lar CSS değişkeni veya Tailwind teması (`tailwind.config`/`@theme`); erişilebilir bileşen tabanı (Radix, shadcn/ui, React Aria) tercih.

## KEY: qa
- Vitest/Jest + React Testing Library (rol ve metinle sorgula, uygulama detayıyla değil); E2E Playwright.

## KEY: devops
- `npm run build`, `npm run lint`, `npm test --if-present`; Next.js için `output: "standalone"` imajı.

## KEY: security
- `dangerouslySetInnerHTML` yalnızca temizlenmiş (DOMPurify) içerikle; token `localStorage` yerine HttpOnly cookie.
