# Generics Support

In **SwiftyMocky**, we are supporting generics for methods generation, as well as for generic constrained methods in mocked protocols.

## Protocols with generic methods

We support generic constrained methods in protocols definition, so something like below:

```swift
//sourcery: AutoMockable
public protocol HistorySectionMapperType: AnyObject {
    func map<T: DateSortable>(_ items: [T]) ->  [(key: String, items: [T])]
}
```

Will generate valid mock.

Please have in mind, that generic methods are problematic in a lot of cases, so you could experience:

1. AutoComplete issues for given, perform and verify: - use full `<MockName>.Given.` for getting autocomplete.
1. Use full `.any(Value.Type)` instead of `.any`, to avoid ambiguity.
1. Matching issues - if you are using generic parameters as `.value`, you might need to add additional comparators to `Matcher` instance. However, it should be handled for most of basic types.
1. When working with methods like `func decode<T>(_ type: T.Type, data: Data) -> T`, it will require to register comparator for every custom `T.Type` used, like `Matcher.default.register(CustomType.Type.self)` - or just use `.any(Custom.self)`

## Protocols with generic subscripts

We support generic subscript, but for now they need to annotated manually, like below:

```swift
//sourcery: AutoMockable
public protocol ProtocolWithGenericSubscript: AnyObject {
    //sourcery: associatedtype = "T: Sequence"
    subscript<T: Sequence>(_ items: [T]) -> Int where T.Element: Equatable { get set }
}
```

Annotations associatedtype should contain everything in <>, while where at the end gets autoparsed. That will generate a valid mock.

Please have in mind, that generic methods are problematic in a lot of cases, so you could experience. They generally match the ones of generic method above.

## Protocols with associated types

Protocols with associated types are mocked as generic classes, with one generic parameter per associated type. No annotations are needed: the generic parameters and their constraints come from the protocol declaration. Primary associated types come first, in the order they are listed in `protocol P<A, B>`; the other associated types follow in declaration order.

```swift
//sourcery: AutoMockable
public protocol FetchUseCaseSpec<Payload>: Sendable {
    associatedtype Payload: Decodable & Equatable & Sendable

    var value: Payload? { get }

    func fetch() async throws
}

//sourcery: AutoMockable
public protocol Mapable<Input, Output> {
    associatedtype Input
    associatedtype Output

    func map(_ input: Input) -> Output
}

//sourcery: AutoMockable
protocol ProtocolWithWhereAfterDefinition {
    associatedtype T: Sequence where T.Element: Equatable

    func methodWithType(t: T) -> Bool
}
```

Definitions above will produce:

```swift
public final class FetchUseCaseSpecMock<Payload: Decodable & Equatable & Sendable>: FetchUseCaseSpec, Mock, @unchecked Sendable {
open class MapableMock<Input, Output>: Mapable, Mock {
open class ProtocolWithWhereAfterDefinitionMock<T: Sequence>: ProtocolWithWhereAfterDefinition, Mock where T.Element: Equatable {
```

Use them with concrete types, like `MapableMock<Int, String>()`.

Associated types inherited from another protocol are handled too. Constraints that the protocol adds (`protocol P: Repository where Entity: EntityProtocol`) become constraints of the generic parameter, and associated types fixed to a concrete type (`where Entity == SomeObject`) become a `typealias` in the mock instead of a generic parameter.

> Generic classes cannot have static stored properties, so protocols with associated types **and** static members cannot be mocked.

### Overriding with annotations

You can still declare the generic parameters explicitly with `associatedtype` annotations. When present, they replace what is read from the declaration:

```swift
//sourcery: AutoMockable
//sourcery: associatedtype = "T1: Sequence"
//sourcery: associatedtype = "T2: Comparable, EmptyProtocol"
protocol AVeryAssociatedProtocol {
    associatedtype T1: Sequence
    associatedtype T2: Comparable, EmptyProtocol

    func fetch(for value: T2) -> T1
}
```

Definition above will produce:

```swift
open class AVeryAssociatedProtocolMock<T1,T2>: AVeryAssociatedProtocol, Mock where T1: Sequence, T2: Comparable, T2: EmptyProtocol {
```

## Generic Protocols constrained to type

In some scenarios, you might end up defining protocol "inheriting" from generic protocol and constraining it to some specific type:

```swift
protocol SomeObjectRepository: Repository where Entity == SomeObject { }

protocol Repository {
    associatedtype Entity: EntityType

    func store(_ entity: Entity)
    func getEntity(id: String) -> Entity
}

protocol EntityType {
    var id: String { get }
}
```

The mock of `SomeObjectRepository` gets `typealias Entity = SomeObject` automatically. You can also set it explicitly (for example, to use a different type) with a **typealias** annotation:

```swift
//sourcery: AutoMockable
//sourcery: typealias = "Entity = SomeObject"
protocol SomeObjectRepository: Repository where Entity == SomeObject { }
```
