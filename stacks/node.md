# STACK: node - Node.js / TypeScript (Express, NestJS, Fastify)

## KEY: architect
- Yapı: özellik modülleri (NestJS modülleri ya da `src/modules/<özellik>`); route → service → repository; çerçeve kodu iş mantığından ayrı.

## KEY: backend
- TypeScript `strict`; `any` yok. Girdi şeması zod/class-validator/TypeBox (projede hangisi varsa) ile route girişinde doğrulanır.
- Event loop'u bloklama: `fs.*Sync`, büyük JSON parse, CPU-yoğun iş ana thread'de yapılmaz (worker_threads veya kuyruk).
- Her promise `await` edilir veya açıkça yakalanır; `unhandledRejection` loglanır. `fetch`'e `AbortSignal.timeout(...)` verilir.
- Hata: merkezi error middleware/exception filter; yanıt tek formatta.
- Ayarlar ortam değişkeninden şemayla doğrulanarak okunur (ör. zod ile `env.ts`).
- İncele: `package.json` scripts ve bağımlılıklar, `tsconfig.json`, giriş dosyası (`src/main.ts`, `server.ts`, `app.ts`).

## KEY: db
- ORM: Prisma, TypeORM, Drizzle, Sequelize veya Mongoose (projede hangisi varsa). İlişkiler `include`/`relations`/`populate` ile tek sorguda.
- Migration: ORM'in migration aracı (`prisma migrate`, `typeorm migration:*`, `drizzle-kit`); `synchronize: true` canlıda yasak.
- Ham sorgu yalnızca parametreli (Prisma `$queryRaw` tagged template, `?`/`$1` yer tutucular).

## KEY: realtime
- Canlı kanal: Socket.IO veya `ws`/SSE; çoklu instance'ta Redis adapter. Kuyruk/iş: BullMQ (Redis) veya broker istemcisi; işler idempotent.

## KEY: qa
- Vitest veya Jest (projede hangisi varsa) + Supertest; E2E Playwright. Komut: `npm test`.

## KEY: devops
- Derleme/test: `npm ci`, `npm run build --if-present`, `npm test --if-present`; kilit dosyası (package-lock/pnpm-lock/yarn.lock) hangisiyse o paket yöneticisi.
- İmaj: çok aşamalı, `node:<lts>-alpine` veya distroless, `NODE_ENV=production`, root olmayan kullanıcı.

## KEY: security
- `helmet`, oran sınırlama (`express-rate-limit` / `@fastify/rate-limit`); `npm audit` uyarılarını izle; `eval`/`child_process` girdisini denetle.

## KEY: refactor
- `await` edilmemiş promise'ler, callback cehennemi, `require`/`import` karışımı ve tekrar eden try/catch bloklarını ara.
