# Changelog

All changes to SwiftyMocky project will be documented in this file.

-----

## __4.4.1__ / 2026

#### Added:
* Protocols with associated types are mocked without annotations: generic parameters and their constraints are read from the declaration. Primary associated types (`protocol Mapable<Input, Output>`) come first, in their declared order, so `protocol FetchUseCaseSpec<Payload>: Sendable { associatedtype Payload: Decodable & Equatable & Sendable }` produces `public final class FetchUseCaseSpecMock<Payload: Decodable & Equatable & Sendable>: FetchUseCaseSpec, Mock, @unchecked Sendable`. Associated types inherited from parent protocols are included; `where Entity: P` adds a constraint and `where Entity == X` adds `typealias Entity = X` to the mock
* `associatedtype` annotations still take precedence and generate the same code as before

## __4.4.0__ / 2026

#### Changed:
* CLI: dropped the unmaintained [ShellOut](https://github.com/JohnSundell/ShellOut) dependency; Sourcery and Mint commands run through a small `Foundation.Process` helper (still via `/bin/bash -c`, so Mockfile `sourceryCommand` values work as before)
* CLI: dropped the unmaintained [Chalk](https://github.com/luoxiu/Chalk) dependency (and its Rainbow dependency); output is styled by a small built-in ANSI helper. Colors are off when output is not a terminal, for `TERM=dumb`, and when `NO_COLOR` is set
* CLI: argument parsing moved from the unmaintained [Commander](https://github.com/kylef/Commander) to Apple's [swift-argument-parser](https://github.com/apple/swift-argument-parser). Commands and flags are unchanged (including `--disableCache`); every command now has `--help`, there is `--version`, and usage errors (unknown flag, missing mock name for `watch` / `generate --watch`) exit with code 64. Previously `generate --help` was treated as a mock name
* `rake docs` makes the paths in `docs/undocumented.json` repo-relative

## __4.3.1__ / 2026

#### Added:
* Swift Testing support: inside a `@Test`, `Verify` failures and missing stubs are reported with `Issue.record` at the failing line (no XCTest interop needed); outside Swift Testing they go to XCTest as before
* Mocks for protocols that inherit `Sendable` (directly or through another protocol) are generated as `public final class …: Mock, @unchecked Sendable`, so protocols like `protocol DataProviding: Sendable { func getData<T: Decodable>(from url: String) async throws -> T }` can be mocked in Swift 6 mode
* All generated mocks keep their mutable state (invocations, givens, performs, stubbed property values, matcher, policies, file/line) in a private `MockState` struct inside a `LockedValue` (now public), so it can only be reached under the lock. Parameter matching and perform closures run outside the lock. Previously only method invocations were synchronized
* `Matcher` is thread-safe (`@unchecked Sendable`): registered comparators and the failure location are lock-protected

#### Changed:
* A missing stub (or another fatal mock error: no comparator registered, failed return-value cast) now traps with `fatalError` instead of calling `exit(0)`, so a test run can no longer stop midway with a success exit status. `FatalErrorUtil.set` still allows a custom handler
* `rake test` regenerates templates, CLI assets and mocks, then runs `swift test` (was `ice test`)
* `MockError.notStubed` renamed to `MockError.notStubbed`; the old name is kept as a deprecated alias, so existing code and previously generated mocks still compile
* Removed the unused standalone `Shared` SwiftPM target (its sources are compiled into `SwiftyMocky` and `SwiftyPrototype`)
* SwiftyPrototype: `MockyAssert` default `file:` argument is now `#filePath` (was `#file`), matching SwiftyMocky
* `MockyAssert`/`MockyAssertion` and `SwiftyMockyTestObserver` live once in shared sources; SwiftyPrototype keeps its no-XCTest behaviour via the `SWIFTY_PROTOTYPE` compilation condition
* SwiftPM test suite now includes async method and throwing getter examples (stale macOS 12 excludes removed)
* Renamed test target `RuntimeLibaryTests` to `RuntimeLibraryTests`
* Example project: async method and throwing getter examples moved from `Swift5.5` to `Concurrency` (no longer `@available`-gated) and are part of the iOS, macOS and tvOS targets; removed the separate `Mocky_Example_iOS_15` / `Mocky_Tests_iOS_15` targets, their schemes and the `IOS15` flag

#### Fixed:
* Missing subscript stub failure printed the literal text `noStubDefinedMessage` instead of the actual message

## __4.3.0__ / 2026

#### Breaking:
* Dropped CocoaPods and Carthage support - SwiftyMocky and SwiftyPrototype are distributed via Swift Package Manager only (CLI via SPM, Mint or `make`)
* Requires Sourcery 2.4.1 (templates header `Required Sourcery: 2.4.1`)
* Package requires swift-tools-version 6.0 and macOS 14 (XcodeProj 9 requirement)
* Built in Swift 6 language mode. Generated mocks compile in Swift 6 mode and require a Swift 5.10+ compiler (`nonisolated(unsafe)`)
* `file:` default arguments use `#filePath` instead of `#file`, so failures are reported at the right location in Swift 6 mode
* Removed unused CLI constant `kSwiftyMockyCommand`; `kSourceryVersion` and `kDefaultSourceryCommand` are now `let`

#### Concurrency:
* `Matcher.default`, `Matcher.fatalErrorHandler`, `MockyAssertion.handler` and internal fatal-error/test-observer state are now lock-protected (same public API)
* Generated mocks: static stubbing state is `nonisolated(unsafe)`; getter helpers no longer shadow a generic mock's `T`

#### ExistentialAny:
* Generated mocks compile cleanly with the `ExistentialAny` upcoming feature (`willThrow: any Error...`)
* Optional existentials are generated as `(any P)?` / `(any P)!`. Sourcery 2.x normalizes them to `any P?`, which compilers before Swift 6.4 reject
* The project itself builds with `ExistentialAny` enabled, and the example project covers `any P` in every supported position

#### Changed:
* Updated dependencies: XcodeProj 9.17.8, Yams 6.2.2
* Example project consumes SwiftyMocky as a local Swift package

#### Fixed:
* cli: excluded files in Mockfile were ignored by Sourcery 2.x (relative / differently-cased paths)
* cli: `INFOPLIST_FILE` lookup with XcodeProj 9 build settings

-----

## __4.1.0__ / 2021

#### Added:
+ moved CLI to main repo (old will be deprecated)
+ protocol compositions (@erneestoc  Ernesto Cambuston)
+ SwiftLint rules support (@migonin Mikhail Igonin)
+ cli binary in the repo
+ cli: resolving proper Sourcery version and binary path (mint is no longer default if Pods used)

#### Fixed:
* Fixed some concurrency issues
* Fixed several matcher and compare issues
* Fixed availability for Swift 5.5
* Fixed other basic issues and changes for Sourcery 1.6.0
* Fixed observer setup when the test is marked as async
* Fixed CLI dependencies (@SergeyKovalenko Sergey Kovalenko)
* Moved tests from travis to github actions

-----

## __4.0.4__ / 2020

#### Fixed:
* Fixed concurrency issue, synchronized mock invocations in/out via private queue.
* Fixed missing annotations for stubbing with producer (Jean-Charles Dessaint)
* Fixed compilation of pod library for Xcode 12.5 (beta) (Emanuel Munteanu)
* Conditionally import XCTest related stuff in SwiftTestObserver (Mark DiFranco)

-----

## __4.0.3__ / 2020

#### Fixed:
* Fixed issues for Sourcery 1.0.2+, resulting in broken mocks
* Fixed issues with @available for methods returning values
* Fixed issues with unnamed parameters handling
* Updated matcher for sequences,
* Fixed issue with mutating annotation breaking generated mock

-----

## __4.0.2__ / 2020

skipped

-----

## __4.0.1__ / 2020

#### Fixed:
* Fixed issues with access modifiers for properties

-----

## __4.0.0__ / 2020

### Important:
* **CLI** is extracted to separate repo

#### Added:
* SwiftyPrototype is now separat library, so it is now possible to use SwiftyMocky to both test & prototype (fake) app.
* Support for methods with variadic parameters
* Support for `@available` and `@objc` annotations
* Refined assertion messages
* Made it easier to ship generated mocks with project, allowing to use them by 3rd party
* Resolved problem with ambiguity for generic methods that throws
* Matcher issues should be more prominent and easier trackable
* Matcher should fail test instead of crashing whenever possible
* Verify now have better failure messages, including best matching invocations
* `typealias` annotation to workaround problems with multiple types from different modules sharing same name.

#### Deprecated:
* all methods and properties marked previously as deprecated are now removed.

#### Fixed:
* Mock generation for protocols with internal types (@truebucha)
* Pinned CLI dependencies (@ohitsdaniel)
* Added missing tvOS and macOS support for carthage

## __3.4.0__ / 2019

#### Added:
* New typealias "annotation", allowing to fix common issues with generic protocols and ambigious class names
* A "sourcery" section to mockfile, to specify additional sourcery configurations to execute during generation
* `resetMock(...)` methods to reset mock internals
* New tests suite for Xcode 11.2 (Swift 5.2)

#### Deprecated:
* deprecated `clear()` method on `StaticMock` in favour of `resetMock(...)`

#### Fixed:
* Fixed Parameter ExpressibleByArrayLiteral init, by @chuckluck44 (Charley Luckhardt)
* Fixed Xcode 11 support by @glyuck (Vladimir Lyukov)
* Fixed typos in Readme, by @iliaskarim and @mikeakers (Mike Akers)
* Fixed tests for swift 5.0 and linux tests

## __3.3.4__ / 2019

#### Fixed:
* Fixed problem with not printable ASCI characters by @timedelta (Bryan Nova)
* Fixed problem with missing generic constraints by @demalex (Alex Demishkevych)

-----

## __3.3.3__ / 2019

#### Fixed:
* Swift 5.0 issue with custom assertions not compiling

-----

## __3.3.2__ / 2019

#### Fixed:
* Fixed problems with multiple mocks being part of same target by @davidmtamas

-----

## __3.3.1__ / 2019

#### Fixed:
* Removed leftover swift version setting to 5.0 from SwiftyPrototype target, causing problems for Carthage setup

-----

## __3.3.0__ / 2019

#### Added:
* Added SwiftyMocky CLI, simplifying setup and providing `doctor` feature
* Added support for Swift Package Manager (SPM)
* New configuration file for working with multiple targets - `Mockfile`
* Fixed redundant constraints for methods with stripped generics (@tarbayev)
* Added Argument captor by @timedelta (Bryan Nova)

#### Removed:
* dropped Swift 4.0, SwiftyMocky now requires Swift 4.1+
* dropped MockyCustom subspec, new subspec is Prototyping, for Carthage SwiftyPrototype

-----

## __3.2.0__ / 2019

#### Added:
* Fixed issues with naming, as internal name `Product` tend to conflict with Mocked classes
* Swift 5.0 support, fixes for optional types casting
* Integrated Sourcery 0.16.0, fixed issues resulting in breaking with newest Sourcery

#### Removed:
* __No more support for Swift 3.x__
* All Given methods, that were marked as `deprecated` in SwiftyMocky 3.x, are now __unavailable)).

-----

## __3.1.0__ / 2019

#### Added:
* Parameter convenience constructing as `.notNil`, when Parameter wraps an optional type
* Convenience `Count.once` as syntactic sugar for `1` for `Verify`
* Proper integration with projects that already use Sourcery (@laxmorek)

#### Fixed:
* Fixed generating mocks for methods that are throwing, and returning Self in the same time
* Fixed associated types protocols generation, when methods generic constrained

-----

## __3.0.0__ / 2018

#### Added:
* Parameters handling values expressible by literals, are now also expressible by literals
* Gracefully fail when return value is not stubbed
* Support for subscripts
* Stubbing policy, and support for recording sequence of return values
* Sequencing policy, which allows to change order in which stubs are processed
* Given for properties

#### Deprecated:
* deprecated VerifyProperty
* deprecated setters for readonly properties
* deprecated Given constructors not matching method signature (argument labels fix)

#### Fixed:
* multiple generation issues, like unnamed method parameters and esaping paramters names
* fixed issues with generics handling, when some attributes was not recognized as genric
* fixed issues with names collisions for methods different only in argument labels

-----

## __2.1.0__ / 2018

#### Fixed:
* handling @escaping when converting to Any (XCode10)
* minor improvements for XCode10 and Swift 4.2
* updated documentation

-----

## __2.0.1__ / 2018

#### Fixed:
* methods generation when differ only in return types
* moved lint rules to top (Lammert Westerhoff)
* updated minimal iOS deployment version (Igor Bulaya)

-----

## __2.0.0__ / 2018

#### Added:
* Support `Verify` for properties
* `Count` object, for easier specification of expected `Verify` results
* `Parameter` case `.matching`, allowing to specify custom rules for matching
* Exclude sources documentation
* Protocol 'inheritance' test
* Support for `Self` requirements
* Dropped `XCTest` dependency
* Additional `Custom` subspec, for non XCTest depending cases

#### Fixed:
* handling `T.Type` generic parameters

-----

## __1.0.2__ / 2017

#### Added:
* Code of contribution
* Code of conduct
* Default Matcher cases for basic types

#### Fixed:
* Handling of different Swift versions, checked on:
    * Swift 3.1 Xcode 8.3 and Xcode 8.3.3
    * Swift 3.2 Xcode 9
    * Swift 4.0.x Xcode 9
* Fixed links for cocoapods.org expanded site

-----

## __1.0.1__ / 2017

#### Fixed:
* Missing Parameter case for ValueType both Sequence and Equatable, causing compile error under Swift 3.x in XCode 9
* Images not showing in expanded description on cocoapods.org
* Documentation link based on tag, not commit

-----

## __1.0.0__ / 2017

#### Added:
* Support for generics
* Support for static members
* Different Swift versions support
* Matcher convenience registrations
* More extensive documentation

#### Updated:
* Simplified Mock template
* Generated code simplified and beautified
* Renamed ...Proxy to `Given`,`Verify`,`Perform`
* Reduced generation time

#### Fixed:
* Comparing parameters
* Matcher comparing issues

-----

## __0.9.0__ / 2017

#### Added:
* basic generation flow
* basic documentation
* readme
* template
* basic swift 3.1 support

#### Updated:
* Wrapping methods into `Proxy`
* Example tests

-----

## 0.1.0 - 0.4.0 / 2017

* Initial commit
* Foundation of __SwiftyMocky__ project
* Tests and CI setup
