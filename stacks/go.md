# STACK: go - Go

## KEY: architect
- Yapı: `cmd/<uygulama>`, `internal/<alan>` (handler, service, store); arayüzler kullanıldığı pakette tanımlanır, küçük tutulur.

## KEY: backend
- Her I/O fonksiyonu ilk parametre olarak `ctx context.Context` alır ve aşağı iletir; `http.Server` ve istemcilerde zaman aşımı ayarlı.
- Hatalar sarılarak döner (`fmt.Errorf("...: %w", err)`), yutulmaz; `panic` yalnızca başlangıçta.
- Goroutine sızıntısı yok: her goroutine'in bitiş koşulu (ctx, kanal kapanışı) olur; paylaşılan durum mutex veya kanalla korunur.
- Router: net/http (1.22+ desenleri), chi, gin veya echo (projede hangisi varsa).
- İncele: `go.mod`, `cmd/`, `internal/`, Makefile.

## KEY: db
- database/sql + sqlc/sqlx veya GORM/ent (projede hangisi varsa); sorgular `$1`/`?` parametreli; `rows.Close()` ve `rows.Err()` kontrolü.
- Migration: golang-migrate, goose veya atlas.

## KEY: realtime
- Canlı kanal: gorilla/websocket veya nhooyr/websocket, SSE; kuyruk: NATS, Kafka (franz-go/sarama), RabbitMQ (amqp091); worker havuzu context ile kapanır.

## KEY: qa
- Tablo tabanlı testler, `t.Run`, `httptest`; yarış kontrolü `go test -race ./...`.

## KEY: devops
- Derleme/test: `go build ./...`, `go vet ./...`, `go test ./...`; imaj: çok aşamalı, `CGO_ENABLED=0`, distroless/scratch.

## KEY: security
- `govulncheck ./...`; şablonlarda `html/template` (otomatik kaçış), `crypto/rand` ile rastgele değer.

## KEY: refactor
- Görmezden gelinen hata dönüşleri (`_ =`), çok büyük arayüzler ve kopyalanan `sync.Mutex` değerlerini ara.
