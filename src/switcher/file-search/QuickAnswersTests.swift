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
        for query in ["", "100", "usd", "100 usd usd", "100 file", "báo cáo 100 trang", "0 usd", "vnd 5 vnd", "do an 2", "100 usd nhanh"] {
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
        for (query, id) in [("tắt wifi", "wifiOff"), ("Tắt Wi-Fi", "wifiOff"), ("khoá máy", "lock"), ("khóa  máy ", "lock"), ("dark mode", "dark"), ("cho máy ngủ", "sleep"),
            ("tắt wifi giúp t đi", "wifiOff"), ("m ơi mở bluetooth lên nhé", ""), ("bật bluetooth", "bluetoothOn"), ("tăng âm lượng", "volumeUp"), ("cho nhỏ lại", "volumeDown"), ("tắt nhạc", "play"), ("bài tiếp theo", "next"),
            ("chụp màn hình", "screenshot"), ("ẩn hết cửa sổ", "showDesktop"), ("tắt nền tối", "light"), ("huỷ hẹn giờ", "timersOff"), ("mở thư mục tải về", "openDownloads"), ("dọn thùng rác", "emptyTrash"), ("tắt máy", "shutdown"), ("khởi động lại máy đi", "restart")] where !id.isEmpty {
            let (isSure, found) = vietnamese.command(query)
            XCTAssertTrue(isSure, query)
            XCTAssertEqual(found.map { $0.act }, [.run(id)], query)
        }
        let (isSure, found) = vietnamese.command("tắt")
        XCTAssertFalse(isSure)
        XCTAssertEqual(found.map { $0.act }, [.run("wifiOff"), .run("bluetoothOff"), .run("screenOff"), .run("light"), .run("mute"), .run("play"), .run("awakeOff"), .run("timersOff"), .run("shutdown")])
        XCTAssertEqual(vietnamese.command("tắt máy").answers.map { $0.asksTwice }, [true])
        XCTAssertEqual(vietnamese.command("tắt wifi").answers.map { $0.asksTwice }, [false])
        for query in ["", "ta", "báo", "wifi password", "báo cáo tắt máy", "hình ảnh lớp", "mở bài luận văn", "nhạc nền", "nhắc bài"] { XCTAssertTrue(vietnamese.command(query).answers.isEmpty, query) }
    }

    /// Thursday 24 December 2026, 13:00
    private func later() -> QuickAnswers {
        var answers = answers("vi_VN")
        answers.now = { Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 13))! }
        answers.findApp = { name, isOpen in
            ["zalo": "Zalo", "google chrome": "Google Chrome", "chrome": "Google Chrome", "word": isOpen ? nil : "Microsoft Word"][name] ?? nil
        }
        return answers
    }

    func testCommandsWithWords() {
        let answers = later(), google = "https://www.google.com/search?q="
        for (query, id, values) in [("âm lượng 50", "volume", ["50"]), ("tăng âm lượng lên 80%", "volume", ["80"]), ("chỉnh độ sáng 30", "brightness", ["30"]), ("mở zalo giúp t đi", "openApp", ["Zalo"]), ("tắt chrome", "quitApp", ["Google Chrome"]),
            ("mở app Word", "openApp", ["Microsoft Word"]), ("mở facebook", "openSite", ["https://www.facebook.com"]), ("vào yt nha", "openSite", ["https://www.youtube.com"]), ("facebook.com", "url", ["https://facebook.com"]),
            ("tìm quán ăn ngon trên google", "url", [google + "qu%C3%A1n%20%C4%83n%20ngon"]), ("google a&b=c", "url", [google + "a%26b%3Dc"]), ("youtube nhạc lofi", "url", ["https://www.youtube.com/results?search_query=nh%E1%BA%A1c%20lofi"]),
            ("dịch xin chào sang tiếng anh", "url", ["https://translate.google.com/?sl=auto&tl=en&text=xin%20ch%C3%A0o"]), ("chỉ đường tới Hồ Gươm", "url", ["https://www.google.com/maps/dir//H%E1%BB%93%20G%C6%B0%C6%A1m"]),
            ("cài đặt âm thanh", "settings", ["com.apple.Sound-Settings.extension sound"]), ("chỉnh hình nền", "settings", ["com.apple.Wallpaper-Settings.extension personalization-background"]), ("giữ máy thức 2 tiếng", "awake", ["7200.0"]),
            ("nhắc t uống nước sau 20 phút", "remind", ["1200.0", "uống nước"]), ("20 phút nữa nhắc t Uống nước nhé", "remind", ["1200.0", "Uống nước"]), ("nhắc tôi 5 phút nữa tắt bếp", "remind", ["300.0", "tắt bếp"]),
            ("nhắc mình họp nhóm lúc 3h chiều", "remind", ["7200.0", "họp nhóm"]), ("nhắc đi ngủ lúc 11h", "remind", ["36000.0", "đi ngủ"]), ("hẹn giờ 10 phút", "remind", ["600.0", ""]), ("báo thức 6h30 sáng", "remind", ["63000.0", ""])] {
            let (isSure, found) = answers.command(query)
            XCTAssertTrue(isSure, query)
            XCTAssertEqual(found.map { $0.act }, [.run(id, values)], query)
        }
        XCTAssertEqual(answers.command("nhắc t uống nước sau 20 phút").answers[0].title, "Nhắc: uống nước")
        XCTAssertEqual(answers.command("hẹn giờ 90 phút").answers[0].title, "Hẹn giờ 1 tiếng 30 phút")
        XCTAssertFalse(answers.command("dịch vụ").isSure)
        XCTAssertFalse(answers.command("youtube").isSure)
        XCTAssertEqual(answers.command("tắt word").answers, [])
        XCTAssertEqual(answers.webSearch("mèo")?.act, .run("url", [google + "m%C3%A8o"]))
    }

    func testDays() {
        let answers = later()
        for (query, title) in [("hôm nay thứ mấy", "Thứ Năm"), ("còn bao nhiêu ngày nữa tới Tết", "Còn 44 ngày tới Tết Nguyên đán"), ("mấy ngày nữa đến 14/2", "Còn 52 ngày tới"), ("còn mấy ngày tới noel", "Mai là Noel"), ("bao nhiêu ngày nữa đến 24/12", "Hôm nay là")] {
            XCTAssertTrue(answers.command(query).answers.first?.title.hasPrefix(title) == true, "\(query): \(answers.command(query).answers.first?.title ?? "")")
        }
    }

    func testUnits() {
        let answers = answers("vi_VN")
        for (query, title) in [("5 km sang mile", "3,1069 mile"), ("5km ra m", "5.000 m"), ("70kg to lb", "154,3236 lb"), ("37,5 độ c sang độ f", "99,5 °F"), ("100 f sang c", "37,7778 °C"), ("1 inch bằng bao nhiêu cm", "2,54 cm"),
            ("đổi 2 cây vàng sang gam", "75 g"), ("90 phút sang giờ", "1,5 giờ"), ("5 yến ra kg", "50 kg"), ("2 gb sang mb", "2.048 MB")] {
            XCTAssertEqual(answers.conversion(query)?.title, title, query)
        }
        XCTAssertEqual(answers.conversion("5 km sang mile")?.subtitle, "5 km · Kilômét")
        for query in ["5 km", "5 km sang kg", "10 m m", "km sang m", "bài 5 m"] { XCTAssertNil(answers.conversion(query), query) }
        XCTAssertEqual(answers.sum("25*4 bằng bao nhiêu")?.title, "= 100")
        XCTAssertEqual(answers.sum("25*4=")?.title, "= 100")
        XCTAssertEqual(answers.exchange("100 usd là bao nhiêu tiền việt"), Exchange(amount: 100, from: "USD", to: "VND"))
    }

    func testTimes() {
        for (text, seconds) in [("1h30", 5400), ("1 tieng ruoi", 5400), ("nua tieng", 1800), ("30s", 30), ("25", 1500), ("2 gio 15 phut", 8100), ("1,5 gio", 5400)] { XCTAssertEqual(QuickTimes.duration(text), Double(seconds), text) }
        for text in ["", "phut", "5 bai", "10 phut 2 gio", "0 phut", "30 gio", "5 phut 3"] { XCTAssertNil(QuickTimes.duration(text), text) }
        for text in ["", "3", "25:70", "26h", "chieu"] { XCTAssertNil(QuickTimes.clock(text, now: Date(), calendar: .current), text) }
        XCTAssertNil(QuickTimes.day("31/2", now: Date(), calendar: .current))
    }
}
