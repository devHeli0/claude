---
paths: ["**/*.java"]
---
# Java 21+ and Spring Boot 3+

- Baseline: Java 21 and Spring Boot 3. Check the project's versions before using newer APIs. If it's older, say so and follow its version; don't upgrade unasked.
- No preview features unless the build enables them.
- The project's existing style, libraries and package layout win over these rules.

## Language

- Records for immutable data carriers; not for JPA entities.
- Sealed types plus pattern-matching `switch` for closed sets of cases. Use switch expressions without `default` over sealed types and enums, so the compiler flags missing cases.
- Return `Optional` for "may be absent"; never use it for fields or parameters. Return empty collections, never null.
- Return unmodifiable collections (`List.copyOf`, `Stream.toList()`).
- Never use `var` unless I ask; write the explicit type.

## Errors and resources

- Never swallow exceptions; wrap with the cause. Catch the narrowest type.
- try-with-resources for anything closeable.
- Parameterized SLF4J logging, with the exception as the last argument. MDC isn't inherited by new virtual threads; pass it explicitly. See logging.md.

## Concurrency

- Virtual threads for blocking I/O, not CPU-bound work. Don't pool them; limit concurrency with a `Semaphore`.
- On Java 21-23, avoid blocking I/O inside `synchronized` (it pins the carrier thread); use `ReentrantLock`.
- Restore the interrupt flag when catching `InterruptedException`.

## Spring Boot (if used)

- `jakarta.*`, never `javax.*`, for persistence, validation and servlet.
- Constructor injection with final fields; no field `@Autowired`.
- Group settings in `@ConfigurationProperties` records with `@Validated`; avoid scattered `@Value`.
- `RestClient` (Boot 3.2+) or HTTP interfaces for new blocking calls, not `RestTemplate`. Set timeouts.
- Errors: `@RestControllerAdvice` returning `ProblemDetail`.
- Thin controllers: no entities in or out; map to record DTOs and validate input with `@Valid`.
- Security: `SecurityFilterChain` beans with the lambda DSL. Never disable CSRF or open an endpoint without asking.

## Persistence (if used)

- `@Transactional` on services, not controllers. Self-calls bypass it, and checked exceptions don't roll back by default.
- No remote calls inside a transaction.
- Lazy associations; avoid N+1 with fetch joins, `@EntityGraph` or projections.
- Schema changes go in a new Flyway or Liquibase migration; never edit an applied one. Versioned migrations run once; don't add rerun guards such as `IF NOT EXISTS`.

## Tests

- Run the narrowest one: `./gradlew test --tests <Class>` or `./mvnw test -Dtest=<Class>`.
- JUnit Jupiter, with AssertJ and Mockito only if already present. One behavior per test.
- Plain unit tests first, then slices (`@WebMvcTest`, `@DataJpaTest`); `@SpringBootTest` only when wiring matters.
- `@MockitoBean` on Boot 3.4+, not `@MockBean` (removed in Boot 4).
- Testcontainers with `@ServiceConnection` (Boot 3.1+) over H2 when SQL behavior matters, if already present.
- Don't mock value objects or the class under test. No `Thread.sleep`.
