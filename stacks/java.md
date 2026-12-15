# STACK: java - Java / Kotlin (Spring Boot)

## KEY: architect
- Yapı: paket-özellik (package-by-feature) veya hexagonal (domain, application, adapter); modüler monolitte Spring Modulith uygun.

## KEY: backend
- Constructor injection; alan (`@Autowired` field) enjeksiyonu yok. Ayarlar `@ConfigurationProperties` ile tipli.
- Controller → Service → Repository; Entity dışarı açılmaz, DTO `record` ile.
- Doğrulama `@Valid` + Bean Validation; hata `@RestControllerAdvice` + `ProblemDetail`.
- Bloklayan I/O için Java 21+ sanal thread'ler (`spring.threads.virtual.enabled=true`) veya WebFlux (projede hangisi varsa; ikisini karıştırma).
- Dış çağrılara zaman aşımı (`RestClient`/`WebClient` ayarı).
- İncele: `pom.xml`/`build.gradle(.kts)`, `application.yml`, `@SpringBootApplication` paketi.

## KEY: db
- Spring Data JPA/Hibernate: N+1 için `@EntityGraph` veya `JOIN FETCH`; okuma metotlarında `@Transactional(readOnly = true)`.
- İlişkiler varsayılan `LAZY`; projeksiyon için interface/record DTO.
- Migration: Flyway veya Liquibase (projede hangisi varsa); `ddl-auto=update` canlıda yasak.

## KEY: realtime
- Canlı kanal: Spring WebSocket/STOMP veya SSE (`SseEmitter`). Kuyruk: Spring AMQP / Spring Kafka, `@RetryableTopic` veya DLQ.
- Zamanlanmış iş: `@Scheduled` + çoklu instance'ta ShedLock.

## KEY: qa
- JUnit 5 + Mockito + AssertJ; dilim testleri `@WebMvcTest`/`@DataJpaTest`; entegrasyon Testcontainers. Komut: `mvn -q verify` veya `./gradlew test`.

## KEY: devops
- Derleme: `mvn -q -DskipTests package` / `./gradlew build`; imaj: Temurin JRE veya distroless; Actuator health uçları.

## KEY: security
- Spring Security `SecurityFilterChain`; method security `@PreAuthorize`. CSRF yalnızca durumsuz JWT API'lerde kapatılır.

## KEY: refactor
- Uzun `@Service` sınıfları, `Optional.get()` çağrıları, kapatılmayan kaynaklar (try-with-resources) ve Stream içinde yan etki ara.
