# 0002. Dependency Injection: Factory (not Swift Macros / Resolver / Swinject)

Status: Accepted

**Decision:** Use the [Factory](https://github.com/hmlongco/Factory) framework (v2.3+).

**Why:**
- Swift-native `@Injected` property wrapper — zero boilerplate at call sites
- Compile-time type safety
- Simple test overrides via `Container.shared.{key}.register { mock }`
- Built-in scopes (`.singleton`, `.cached`, `.shared`)

**Rejected alternatives:**
- `@Environment` SwiftUI injection — not suitable for use cases/repositories outside views
- Global singletons — not testable
- Swinject / Resolver — more complex, less Swift-idiomatic
