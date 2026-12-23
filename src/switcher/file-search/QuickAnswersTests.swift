import XCTest

final class QuickAnswersTests: XCTestCase {
    private func answers(_ locale: String, home: String = "VND") -> QuickAnswers {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../../resources/quick-answers.txt")
        return QuickAnswers(try! String(contentsOf: file, encoding: .utf8), isVietnamese: true, locale: Locale(identifier: locale), home: home)
    }

    func testSums() {
        let vietnamese = answers("vi_VN")
        for (query, result) in [("25*4", "100"), ("25 x 4", "100"), ("1+2*3", "7"), ("(1+2)*3", "9"), ("2^3^2", "512"), ("-3 + 5", "2"), ("0,1+0,2", "0,3"), ("10/4", "2,5"), ("1/3", "0,3333333333"),
            ("200 + 10%", "220"), ("20% của 500k", "100.000"), ("2tr - 500k", "1.500.000"), ("1tr5*2", "3.000.000"), ("1.500*2", "3.000"), ("1.234.567+1", "1.234.568"), ("1.5*2", "3"), ("50%", "0,5"), ("3 tỷ : 3", "1.000.000.000"), ("12345678*98765432", "1.219.326.221.002.896")] {
            XCTAssertEqual(vietnamese.sum(query)?.title, "= " + result, query)
        }
        XCTAssertEqual(vietnamese.sum("1.500*2")?.act, .copy("3000"))
        XCTAssertEqual(answers("en_US").sum("1,500*2")?.title, "= 3,000")
        XCTAssertEqual(answers("en_US").sum("1.500*2")?.title, "= 3")
        XCTAssertEqual(answers("en_US").sum("1,234.5+1")?.title, "= 1,235.5")
    }

    func testWhatIsNotASum() {
        for query in ["", "2024", "báo cáo", "25*", "(1+2", "1/0", "2026-12-24", "24/12/2026", "2026-12", "baitap3", "a+b", "1.2.3+1", "1,2,3", "*", "500k", "v1.2"] {
            XCTAssertNil(answers("vi_VN").sum(query), query)
        }
    }

    func testMoney() {
        let vietnamese = answers("vi_VN")
        for (query, amount, from, to) in [("100 usd", 100, "USD", "VND"), ("$100", 100, "USD", "VND"), ("100$", 100, "USD", "VND"), ("usd 100", 100, "USD", "VND"), ("100usd sang eur", 100, "USD", "EUR"), ("100 đô", 100, "USD", "VND"),
            ("500k sang usd", 500_000, "VND", "USD"), ("1tr5 đồng", 1_500_000, "VND", "USD"), ("500000đ", 500_000, "VND", "USD"), ("20 bảng anh to yên", 20, "GBP", "JPY"), ("3*5 euro", 15, "EUR", "VND"),
            ("50 usd vnd", 50, "USD", "VND"), ("5 tr sang đô úc", 5_000_000, "VND", "AUD"), ("1.200 yên nhật", 1200, "JPY", "VND")] as [(String, Double, String, String)] {
            XCTAssertEqual(vietnamese.exchange(query), Exchange(amount: amount, from: from, to: to), query)
        }
        for query in ["", "100", "usd", "100 usd usd", "100 file", "báo cáo 100 trang", "0 usd", "100 usd sang", "vnd 5 vnd", "do an 2", "100 usd nhanh"] {
            XCTAssertNil(vietnamese.exchange(query), query)
        }
        XCTAssertEqual(answers("en_US", home: "USD").exchange("20 eur")?.to, "USD")
        XCTAssertEqual(answers("en_US", home: "USD").exchange("20 usd")?.to, "EUR")
    }

    func testMoneyAnswer() {
        let table = ExchangeRates(Data(#"{"result":"success","time_last_update_unix":1797984151,"rates":{"USD":1,"VND":26000,"JPY":150}}"#.utf8))!
        let answer = answers("vi_VN").answer(Exchange(amount: 100, from: "USD", to: "VND"), table, date: "hôm nay")!
        XCTAssertEqual(answer.title, "2.600.000 VND")
        XCTAssertEqual(answer.facts.first?.value, "1 USD = 26.000 VND")
        XCTAssertEqual(answer.act, .copy("2600000"))
        XCTAssertEqual(answers("vi_VN").answer(Exchange(amount: 100_000, from: "VND", to: "USD"), table, date: "")?.title, "3,85 USD")
        XCTAssertEqual(answers("vi_VN").answer(Exchange(amount: 100_000, from: "VND", to: "USD"), table, date: "")?.facts.first?.value, "1 USD = 26.000 VND")
        XCTAssertNil(answers("vi_VN").answer(Exchange(amount: 1, from: "USD", to: "EUR"), table, date: ""))
        XCTAssertNil(ExchangeRates(Data("<html>".utf8)))
        XCTAssertNil(ExchangeRates(Data(#"{"result":"error"}"#.utf8)))
    }

    func testCommands() {
        let vietnamese = answers("vi_VN")
        for (query, id) in [("tắt wifi", "wifiOff"), ("Tắt Wi-Fi", "wifiOff"), ("khoá máy", "lock"), ("khóa  máy ", "lock"), ("dark mode", "dark"), ("cho máy ngủ", "sleep")] {
            let (isSure, found) = vietnamese.command(query)
            XCTAssertTrue(isSure, query)
            XCTAssertEqual(found.map { $0.act }, [.run(id)], query)
        }
        let (isSure, found) = vietnamese.command("tắt")
        XCTAssertFalse(isSure)
        XCTAssertEqual(found.map { $0.act }, [.run("wifiOff"), .run("screenOff"), .run("mute")])
        for query in ["", "ta", "báo", "wifi password"] { XCTAssertTrue(vietnamese.command(query).answers.isEmpty, query) }
    }
}
