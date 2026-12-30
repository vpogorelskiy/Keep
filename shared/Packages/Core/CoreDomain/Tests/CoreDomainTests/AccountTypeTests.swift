import CoreDomain
import XCTest

final class AccountTypeTests: XCTestCase {
    func testStoredValue_ReadsEveryCurrentType() {
        for type in AccountType.allCases {
            XCTAssertEqual(AccountType(storedValue: type.rawValue), type)
        }
    }

    func testStoredValue_RetiredDebitCard_ReadsAsBankAccount() {
        XCTAssertEqual(AccountType(storedValue: "debitCard"), .bankAccount)
    }

    func testStoredValue_UnknownValue_ReadsAsOther() {
        XCTAssertEqual(AccountType(storedValue: "crypto"), .other)
        XCTAssertEqual(AccountType(storedValue: ""), .other)
    }

    func testDecoding_AcceptsRetiredAndUnknownValues() throws {
        let json = Data(#"["savings", "debitCard", "somethingNew"]"#.utf8)

        let decoded = try JSONDecoder().decode([AccountType].self, from: json)

        XCTAssertEqual(decoded, [.savings, .bankAccount, .other])
    }

    func testEncoding_WritesTheRawValue() throws {
        let data = try JSONEncoder().encode([AccountType.eWallet])

        XCTAssertEqual(String(data: data, encoding: .utf8), #"["eWallet"]"#)
    }

    func testAccountDecoding_RetiredAndUnknownTypes_StillLoadTheAccount() throws {
        let account = Account(id: "acc", name: "Card", type: .cash, currencyCode: "USD")
        var json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(account)) as? [String: Any]
        )

        json["type"] = "debitCard"
        let legacy = try JSONDecoder().decode(Account.self, from: JSONSerialization.data(withJSONObject: json))
        json["type"] = "hologram"
        let future = try JSONDecoder().decode(Account.self, from: JSONSerialization.data(withJSONObject: json))

        XCTAssertEqual(legacy.type, .bankAccount)
        XCTAssertEqual(future.type, .other)
        XCTAssertEqual(future.name, "Card")
    }
}
