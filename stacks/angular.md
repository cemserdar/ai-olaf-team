# STACK: angular - Angular

## KEY: frontend
- Standalone bileşenler, `inject()`; durum için Signals (gerekirse NgRx SignalStore/NgRx); `OnPush` değişiklik algılama.
- RxJS abonelikleri `takeUntilDestroyed()` veya `async` pipe ile kapanır; elle `subscribe` sızıntısı yok.
- HTTP `HttpClient` + interceptor (token, hata); formlar Reactive Forms + tipli `FormGroup`.
- Yeni kontrol akışı (`@if`, `@for` + `track`).
- İncele: `angular.json`, `package.json` (@angular/*), `app.config.ts`, route tanımları.

## KEY: uiux
- Token'lar CSS değişkeni/SCSS; Angular Material veya projedeki UI kütüphanesinin tema sistemi.

## KEY: qa
- Jasmine/Karma veya Jest/Vitest (projede hangisi varsa) + Angular Testing Library; E2E Playwright/Cypress. Komut: `ng test`.

## KEY: devops
- `ng build --configuration production`, `ng lint`; statik çıktı Nginx veya CDN.

## KEY: security
- Angular şablon kaçışına güven; `bypassSecurityTrust*` yalnızca gerekçeyle.
