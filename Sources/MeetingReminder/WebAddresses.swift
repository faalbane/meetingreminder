import Foundation

extension String {
    /// The web addresses in a text, in order. `NSDataDetector` finds them too, but some texts keep it busy
    /// for a second per 1,000 characters, and anybody can send an invitation with one.
    var webAddresses: [URL] {
        split(whereSeparator: \.endsAddress).flatMap(\.addresses).compactMap(URL.init(string:))
    }
}

private extension Character {
    /// Spaces, what a web page has around a link, and signs like "，" or "…".
    var endsAddress: Bool {
        isASCII ? isWhitespace || "<>\"\\^`{|}".contains(self) : !isLetter && !isNumber
    }

    var fitsInHost: Bool { isLetter || isNumber || self == "." || self == "-" }
}

private extension Substring {
    /// The addresses in a word like "(https://example.com)." or "Zoom:zoom.us/j/1".
    var addresses: [String] {
        guard contains("://") else { return bareAddress.map { [$0] } ?? [] }
        var found: [String] = []
        var rest = self
        while let start = rest.range(of: "https?://", options: [.regularExpression, .caseInsensitive])?.lowerBound {
            let address = rest[start...].untilItsBracketCloses
            found.append(String(address.withoutPunctuation))
            rest = rest[address.endIndex...]
        }
        return found
    }

    /// An address without "https://" in front. If it is not a call, the host needs two dots, or
    /// "node.js/react" would be an address too.
    private var bareAddress: String? {
        guard let slash = firstIndex(of: "/"), !self[..<slash].contains("@"),
              let host = self[..<slash].split(whereSeparator: { !$0.fitsInHost }).last else { return nil }
        let labels = host.split(separator: ".")
        guard labels.count > 1, let last = labels.last, last.count > 1, last.allSatisfy(\.isLetter) else { return nil }
        let address = "https://" + self[host.startIndex...].untilItsBracketCloses.withoutPunctuation
        return labels.count > 2 || URL(string: address).flatMap(MeetingService.name) != nil ? address : nil
    }

    /// Up to a bracket that was open before the address began, as in "(https://example.com/a_(b))".
    private var untilItsBracketCloses: Substring {
        var depth = 0
        return prefix { character in
            if "([".contains(character) { depth += 1 }
            if ")]".contains(character) { depth -= 1 }
            return depth >= 0
        }
    }

    private var withoutPunctuation: Substring {
        lastIndex { !".,:;!?'*".contains($0) }.map { self[...$0] } ?? ""
    }
}
