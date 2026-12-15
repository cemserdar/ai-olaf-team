# STACK: ruby - Ruby (Rails)

## KEY: architect
- Rails kuralları (convention over configuration); karmaşık iş mantığı service object / form object içinde, model ve controller ince.

## KEY: backend
- Strong parameters zorunlu; API yanıtı serializer (jbuilder, Alba, Blueprinter) ile.
- Uzun işler Active Job (Sidekiq/GoodJob) ile; ayarlar credentials veya ortam değişkeni.
- İncele: `Gemfile`, `config/routes.rb`, `app/` yapısı, `config/initializers`.

## KEY: db
- N+1 için `includes`/`preload`; okuma için `select`/`pluck`. Migration'lar geri alınabilir (`change`), canlıda `strong_migrations` uyarılarına uy.

## KEY: realtime
- Action Cable veya Turbo Streams; işler idempotent, Sidekiq retry ayarlı.

## KEY: qa
- RSpec veya Minitest (projede hangisi varsa) + FactoryBot; sistem testleri Capybara. Komut: `bin/rails test` veya `bundle exec rspec`.

## KEY: devops
- `bundle exec rubocop`; imaj: resmi Rails Dockerfile şablonu; `RAILS_ENV=production`, asset precompile.

## KEY: security
- Brakeman ve `bundle audit`; `html_safe`/`raw` kullanımlarını denetle.

## KEY: refactor
- Callback zincirleri, şişman modeller ve tekrar eden scope'ları ara.
