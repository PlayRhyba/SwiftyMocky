class Helpers {
    /// Sourcery normalizes `(any P)?` to `any P?` (also `!`, and inside closure types).
    /// Compilers before Swift 6.4 reject `any P?`, so restore the parenthesized form
    /// for every optional existential in the generated code.
    static func parenthesizeOptionalExistentials(_ code: String) -> String {
        let identifier = #"[A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*(?:<[^<>]*>)?"#
        let pattern = #"\bany ("# + identifier + #"(?: ?& ?"# + identifier + #")*)([?!])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return code }
        let range = NSRange(code.startIndex..<code.endIndex, in: code)
        return regex.stringByReplacingMatches(in: code, range: range, withTemplate: "(any $1)$2")
    }
    static func split(_ string: String, byFirstOccurenceOf word: String) -> (String, String) {
        guard let wordRange = string.range(of: word) else { return (string, "") }
        let selfRange = string.range(of: string)!
        let before = String(string[selfRange.lowerBound..<wordRange.lowerBound])
        let after = String(string[wordRange.upperBound..<selfRange.upperBound])
        return (before, after)
    }
    static func extractAssociatedTypes(from annotated: SourceryRuntime.Annotated) -> [String]? {
        if let types = annotated.annotations["associatedtype"] as? [String] {
            return types.reversed()
        } else if let type = annotated.annotations["associatedtype"] as? String {
            return [type]
        } else {
            return nil
        }
    }
    static func extractWhereClause(from annotated: SourceryRuntime.Annotated) -> String? {
        if let constraints = annotated.annotations["where"] as? [String] {
            return " where \(constraints.reversed().joined(separator: ", "))"
        } else if let constraint = annotated.annotations["where"] as? String {
            return " where \(constraint)"
        } else {
            return nil
        }
    }
    /// Extract all typealiases from "annotations"
    static func extractTypealiases(from annotated: SourceryRuntime.Annotated) -> [String] {
        if let types = annotated.annotations["typealias"] as? [String] {
            return types.reversed()
        } else if let type = annotated.annotations["typealias"] as? String {
            return [type]
        } else {
            return []
        }
    }
    /// Generic parameters of a mock class, derived from the mocked protocol's associated types.
    struct GenericClause {
        /// Generic parameter clause for the class declaration, like `<Payload: Decodable & Equatable>`
        var declaration: String = ""
        /// Generic parameter names only, like `<Payload>` - for referring to the mock type
        var usage: String = ""
        /// Trailing where clause for the class declaration, like ` where T.Element: Equatable`
        var whereClause: String = ""
        /// Typealiases for associated types fixed by the protocol, like `Entity = Suggestion`
        var typealiases: [String] = []
    }

    /// Builds the mock's generic clause. An `associatedtype` annotation takes precedence and keeps its
    /// original output; otherwise the protocol's associated types (own and inherited) are used.
    static func genericClause(for type: SourceryRuntime.`Type`) -> GenericClause {
        if let associatedTypes = extractAssociatedTypes(from: type) {
            let modifier = extractGenericTypesModifier(associatedTypes)
            return GenericClause(
                declaration: modifier,
                usage: modifier,
                whereClause: extractGenericTypesConstraints(associatedTypes)
            )
        }
        guard let aProtocol = type as? SourceryRuntime.`Protocol`, !aProtocol.associatedTypes.isEmpty else {
            return GenericClause()
        }

        let annotatedAliases = Set(extractTypealiases(from: aProtocol).map {
            split($0, byFirstOccurenceOf: "=").0.trimmingCharacters(in: .whitespaces)
        })
        let declaration = declarationText(of: aProtocol)
        var clause = GenericClause()
        var names: [String] = []
        var constraints: [String: [String]] = [:]
        var whereRequirements: [String] = []

        for name in orderedAssociatedTypeNames(aProtocol, declaration: declaration) where !annotatedAliases.contains(name) {
            if let fixed = aProtocol.genericRequirements.first(where: { $0.leftType.name == name && $0.relationshipSyntax == "==" }) {
                clause.typealiases.append("\(name) = \(fixed.rightType.typeName.name)")
                continue
            }
            names.append(name)
            if let constraint = aProtocol.associatedTypes[name]?.typeName?.name, constraint != "Any" {
                constraints[name, default: []].append(compositionFromInheritanceList(constraint))
            }
        }
        for requirement in aProtocol.genericRequirements where requirement.relationshipSyntax == ":" {
            let left = requirement.leftType.name
            let root = String(left.split(separator: ".").first ?? "")
            guard names.contains(root) else { continue }
            let right = compositionFromInheritanceList(requirement.rightType.typeName.name)
            if left == root {
                constraints[root, default: []].append(right)
            } else {
                whereRequirements.append("\(left): \(right)")
            }
        }
        for name in names {
            whereRequirements += associatedTypeWhereRequirements(of: name, in: declaration)
        }

        guard !names.isEmpty else { return clause }
        let parameters = names.map { name -> String in
            guard let constraint = constraints[name], !constraint.isEmpty else { return name }
            return "\(name): \(constraint.joined(separator: " & "))"
        }
        clause.declaration = "<\(parameters.joined(separator: ", "))>"
        clause.usage = "<\(names.joined(separator: ", "))>"
        clause.whereClause = whereRequirements.isEmpty ? "" : " where \(whereRequirements.joined(separator: ", "))"
        return clause
    }

    /// Source text of the type declaration, if available.
    static func declarationText(of type: SourceryRuntime.`Type`) -> String? {
        guard
            let path = type.path,
            let range = type.completeDeclarationRange,
            let data = FileManager.default.contents(atPath: path),
            range.offset >= 0, range.offset + range.length <= Int64(data.count)
        else { return nil }
        let bytes = data.subdata(in: Int(range.offset)..<Int(range.offset + range.length))
        return String(data: bytes, encoding: .utf8)
    }

    /// Associated type names ordered: primary associated types (in `protocol P<A, B>` order), then the ones
    /// declared in the protocol body, then any remaining (inherited) ones alphabetically.
    static func orderedAssociatedTypeNames(_ aProtocol: SourceryRuntime.`Protocol`, declaration: String?) -> [String] {
        let all = Set(aProtocol.associatedTypes.keys)
        var ordered: [String] = []
        if let declaration = declaration {
            let name = NSRegularExpression.escapedPattern(for: aProtocol.localName)
            let primary = matches(of: #"\bprotocol\s+"# + name + #"\s*<([^>]*)>"#, in: declaration).first?.first ?? ""
            let primaryNames = primary.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            let declared = matches(of: #"\bassociatedtype\s+(\w+)"#, in: declaration).compactMap { $0.first }
            for name in primaryNames + declared where all.contains(name) && !ordered.contains(name) {
                ordered.append(name)
            }
        }
        return ordered + all.subtracting(ordered).sorted()
    }

    /// Requirements from an associated type's own where clause, e.g. `associatedtype T: Sequence where T.Element: Equatable`
    static func associatedTypeWhereRequirements(of name: String, in declaration: String?) -> [String] {
        guard let declaration = declaration else { return [] }
        let pattern = #"\bassociatedtype\s+"# + NSRegularExpression.escapedPattern(for: name) + #"\b[^\n]*?\bwhere\s+([^\n]+)"#
        guard let clause = matches(of: pattern, in: declaration).first?.first else { return [] }
        let withoutComment = split(clause, byFirstOccurenceOf: "//").0
        return splitTopLevel(withoutComment, by: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// Turns an inheritance list like `Comparable, EmptyProtocol` into `Comparable & EmptyProtocol`
    static func compositionFromInheritanceList(_ list: String) -> String {
        return splitTopLevel(list, by: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " & ")
    }

    /// Splits by separator, ignoring separators nested in `<>`, `()` or `[]`
    static func splitTopLevel(_ string: String, by separator: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        for character in string {
            switch character {
            case "<", "(", "[": depth += 1
            case ">", ")", "]": depth -= 1
            default: break
            }
            if character == separator && depth == 0 {
                parts.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        parts.append(current)
        return parts
    }

    /// Capture groups of every match of the pattern
    static func matches(of pattern: String, in string: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(string.startIndex..<string.endIndex, in: string)
        return regex.matches(in: string, range: range).map { match in
            (1..<match.numberOfRanges).compactMap { index in
                Range(match.range(at: index), in: string).map { String(string[$0]) }
            }
        }
    }

    static func extractGenericsList(_ associatedTypes: [String]?) -> [String] {
        return associatedTypes?.compactMap {
            split($0, byFirstOccurenceOf: " where ").0.replacingOccurrences(of: " ", with: "").split(separator: ":").map(String.init).first
        }.map { "\($0)" } ?? []
    }
    static func extractGenericTypesModifier(_ associatedTypes: [String]?) -> String {
        let all = extractGenericsList(associatedTypes)
        guard !all.isEmpty else { return "" }
        return "<\(all.joined(separator: ","))>"
    }
    static func extractGenericTypesConstraints(_ associatedTypes: [String]?) -> String {
        guard let all = associatedTypes else { return "" }
        let constraints = all.compactMap { t -> String? in
            let splitted = split(t, byFirstOccurenceOf: " where ")
            let constraint = splitted.0.replacingOccurrences(of: " ", with: "").split(separator: ":").map(String.init)
            guard constraint.count == 2 else { return nil }
            let adopts = constraint[1].split(separator: ",").map(String.init)
            var mapped = adopts.map { "\(constraint[0]): \($0)" }
            if !splitted.1.isEmpty {
                mapped.append(splitted.1)
            }
            return mapped.joined(separator: ", ")
            }
            .joined(separator: ", ")
        guard !constraints.isEmpty else { return "" }
        return " where \(constraints)"
    }
    static func extractAttributes(
        from attributes: [String: [SourceryRuntime.Attribute]],
        filterOutStartingWith disallowedPrefixes: [String] = []
    ) -> String {
        return attributes
        .reduce([SourceryRuntime.Attribute]()) { $0 + $1.1 }
        .map { $0.description }
        .filter { !["private", "internal", "public", "open", "optional"].contains($0) }
        .filter { element in
            !disallowedPrefixes.contains(where: element.hasPrefix)
        }
        .sorted()
        .joined(separator: " ")
    }
}
