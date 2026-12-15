# STACK: python - Python (FastAPI, Django, Flask)

## KEY: architect
- FastAPI: `app/` altında router, service, repository, schema katmanları. Django: alan başına app; iş mantığı view'da değil servis/model katmanında.

## KEY: backend
- Tip ipuçları zorunlu; girdi/çıktı şemaları Pydantic (FastAPI) veya DRF serializer (Django).
- FastAPI'de `async def` içinde bloklayan çağrı (requests, senkron DB sürücüsü, `time.sleep`) yok; ya async kütüphane ya `def` endpoint.
- Bağımlılıklar FastAPI `Depends` ile; ayarlar `pydantic-settings` / Django settings + ortam değişkeni.
- Dış HTTP çağrılarına zaman aşımı (`httpx.Client(timeout=...)`).
- İncele: `pyproject.toml`/`requirements*.txt`, giriş (`main.py`, `manage.py`, `wsgi/asgi.py`), paket yöneticisi (uv, poetry, pip).

## KEY: db
- SQLAlchemy 2.x: `select()` stili, ilişkiler `selectinload`/`joinedload`; oturum istek başına. Django ORM: `select_related`/`prefetch_related`, `only()`.
- Migration: Alembic veya Django migrations; elle şema değişikliği yok.
- Ham SQL yalnızca parametreli (`text()` + bind, `cursor.execute(sql, params)`).

## KEY: realtime
- Canlı kanal: FastAPI WebSocket/SSE veya Django Channels. Arka plan/kuyruk: Celery, RQ, Dramatiq veya arq; görevler idempotent, `acks_late` + retry.

## KEY: qa
- pytest + fixture'lar; HTTP için `TestClient`/`httpx.AsyncClient`, Django için `pytest-django`; veri için factory_boy. Komut: `pytest -q`.

## KEY: devops
- Lint/format: ruff (+ mypy varsa). İmaj: `python:<sürüm>-slim`, bağımlılıklar kilit dosyasından, uvicorn/gunicorn ile çalıştırma.

## KEY: security
- Django `DEBUG=False`, `ALLOWED_HOSTS`, CSRF açık; `pickle`/`yaml.load` güvenilmeyen girdiyle yasak; parolalar argon2/bcrypt.

## KEY: refactor
- Değiştirilebilir varsayılan argümanlar, geniş `except Exception`, kapatılmayan dosya/bağlantı (`with` kullanılmamış) ara.
