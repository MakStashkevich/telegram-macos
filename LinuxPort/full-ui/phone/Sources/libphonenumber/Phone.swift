import Foundation
import PhoneBridge

public struct NBPhoneNumber {
    public let countryCode: NSNumber?
    fileprivate let formatted: String
    fileprivate let region: String?
}
public enum NBPhoneNumberFormat { case INTERNATIONAL }
public final class NBPhoneNumberUtil {
    public init() {}
    public enum Failure: Error { case invalid }
    public func parse(_ text: String, defaultRegion: String?) throws -> NBPhoneNumber {
        guard !text.utf8.contains(0), defaultRegion?.utf8.contains(0) != true else {throw Failure.invalid}
        var formatted: UnsafeMutablePointer<CChar>?
        var region: UnsafeMutablePointer<CChar>?
        let code = parse_telegram_phone(text, defaultRegion ?? "ZZ", &formatted, &region)
        defer { free(formatted); free(region) }
        guard code > 0, let formatted, let region else {throw Failure.invalid}
        let country = String(cString: region)
        return NBPhoneNumber(countryCode: NSNumber(value: code), formatted: String(cString: formatted),
            region: country.isEmpty || country == "ZZ" ? nil : country)
    }
    public func format(_ number: NBPhoneNumber, numberFormat: NBPhoneNumberFormat) throws -> String {
        number.formatted
    }
    public func getRegionCode(for number: NBPhoneNumber) -> String? { number.region }
}
