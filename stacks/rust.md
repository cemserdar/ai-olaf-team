# STACK: rust - Rust (Axum, Actix)

## KEY: architect
- Workspace ile crate'lere böl (domain, api, infra); iş mantığı framework'ten bağımsız.

## KEY: backend
- Tokio async; async bağlamda bloklayan iş `spawn_blocking` ile. Kütüphane kodunda `unwrap()`/`expect()` yok, hatalar `thiserror` (kütüphane) / `anyhow` (uygulama).
- Girdi serde ile tipli çözülür ve doğrulanır; durum `State<Arc<...>>` ile paylaşılır.
- İncele: `Cargo.toml` (workspace, feature'lar), `src/main.rs`, router kurulumu.

## KEY: db
- sqlx (derleme zamanı kontrollü sorgular) veya Diesel/SeaORM; migration aracı ile şema değişikliği.

## KEY: realtime
- WebSocket: axum ws / tokio-tungstenite; görevler `CancellationToken` veya kanal kapanışıyla durur.

## KEY: qa
- `cargo test`, entegrasyon testleri `tests/` altında; özellik testleri için proptest.

## KEY: devops
- `cargo fmt --check`, `cargo clippy -- -D warnings`, `cargo test`; imaj: çok aşamalı, distroless/scratch.

## KEY: security
- `cargo audit`; `unsafe` blokları gerekçeli ve incelemeli.

## KEY: refactor
- Gereksiz `clone()`, `Arc<Mutex<>>` aşırı kullanımı ve büyük `match` bloklarını ara.
