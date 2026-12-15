# STACK: php - PHP (Laravel, Symfony)

## KEY: architect
- Laravel: Controller ince, iş mantığı Action/Service sınıflarında; Symfony: servis + bundle yapısı. Alan büyürse modüllere böl.

## KEY: backend
- `declare(strict_types=1);` ve tip bildirimleri; DTO için readonly sınıflar.
- Doğrulama Form Request (Laravel) veya Validator/DTO (Symfony); yanıt API Resource / serializer ile.
- Ayarlar `.env` + config dosyaları; kodda `env()` yalnızca config içinde (Laravel).
- Uzun işler kuyruğa (Laravel Queue / Symfony Messenger); HTTP isteğinde yapılmaz.
- İncele: `composer.json`, `routes/`, `app/Http`, `config/` (Laravel) veya `src/`, `config/packages` (Symfony).

## KEY: db
- Eloquent: N+1 için `with()`, okuma için `select()` ile kolon sınırla; Doctrine: `JOIN FETCH`, hidrasyon modları.
- Migration: Laravel migrations / Doctrine Migrations; ham sorgular bağlı parametrelerle.

## KEY: realtime
- Canlı kanal: Laravel Reverb/Broadcasting veya Mercure; kuyruk işleri idempotent, `tries`/`backoff` ayarlı.

## KEY: qa
- PHPUnit veya Pest; Laravel `RefreshDatabase`, factory'ler. Komut: `composer test` veya `php artisan test`.

## KEY: devops
- `composer install --no-dev --optimize-autoloader`; PHP-FPM + Nginx veya FrankenPHP; OPcache açık.

## KEY: security
- Mass assignment için `$fillable`; Blade/Twig otomatik kaçış; CSRF açık; `composer audit`.

## KEY: refactor
- Şişman controller'lar, facade'larla gizlenmiş bağımlılıklar ve döngü içi sorgular ara.
