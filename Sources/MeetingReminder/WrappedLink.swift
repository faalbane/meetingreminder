import Foundation

extension URL {
    /// The real address behind a link that a mail filter or Google has wrapped in one of its own.
    var unwrapped: URL {
        var url = self
        // Forwarding a message can wrap its links again.
        for _ in 0..<5 {
            guard let inner = url.wrappedAddress.flatMap(URL.init(string:)) else { break }
            url = inner
        }
        return url
    }

    private var wrappedAddress: String? {
        if isOn("safelinks.protection.outlook.com") || isOn("safelinks.protection.office365.us") {
            return parameter("url")
        }
        if host() == "www.google.com" || host() == "google.com", path() == "/url" {
            return parameter("q") ?? parameter("url")
        }
        if isOn("urldefense.com") || isOn("urldefense.proofpoint.com") {
            return Proofpoint.address(in: absoluteString) ?? parameter("u").map { path().hasPrefix("/v2/") ? Proofpoint.version2($0) : $0 }
        }
        return nil
    }

    private func parameter(_ name: String) -> String? {
        URLComponents(url: self, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
    }
}

/// How Proofpoint's urldefense writes the address it has replaced.
private enum Proofpoint {
    static func version2(_ text: String) -> String {
        let encoded = text.replacingOccurrences(of: "-", with: "%").replacingOccurrences(of: "_", with: "/")
        return encoded.removingPercentEncoding ?? encoded
    }

    /// Version 3 leaves the address readable between `__` and `__;` but writes `*` for a character it
    /// does not trust, and `**` and a letter for a run of them. The characters themselves follow in Base64.
    static func address(in link: String) -> String? {
        // No pattern here: one that has to try again and again takes hours on a crafted link.
        guard let start = link.range(of: "/v3/__")?.upperBound,
              let end = link.range(of: "__;", options: .backwards, range: start..<link.endIndex),
              let bang = link.range(of: "!", range: end.upperBound..<link.endIndex) else { return nil }
        var hidden = decode(String(link[end.upperBound..<bang.lowerBound]))[...]
        var rest = link[start..<end.lowerBound]
        var address = ""
        while let character = rest.popFirst() {
            guard character == "*" else {
                address.append(character)
                continue
            }
            var length = 1
            if rest.first == "*", let run = rest.dropFirst().first.flatMap(runLengths.firstIndex(of:)) {
                rest = rest.dropFirst(2)
                length = run + 2
            }
            address += String(hidden.prefix(length))
            hidden = hidden.dropFirst(length)
        }
        // Some mail apps drop the second slash on the way.
        return address.replacing(/^(https?:)\/+/.ignoresCase()) { "\($0.1)//" }
    }

    private static let runLengths = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

    private static func decode(_ base64: String) -> [Character] {
        let standard = base64.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let padded = standard.padding(toLength: (standard.count + 3) / 4 * 4, withPad: "=", startingAt: 0)
        return Data(base64Encoded: padded).map { Array(String(decoding: $0, as: UTF8.self)) } ?? []
    }
}
