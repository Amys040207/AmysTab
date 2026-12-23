using System.Globalization;
using System.IO;
using System.Linq;
using AmysTab.Core;
using Xunit;

public class QuickAnswersTests
{
    private static QuickAnswers Answers(string culture = "vi-VN")
    {
        using (var reader = new StreamReader(typeof(QuickAnswers).Assembly.GetManifestResourceStream("quick-answers.txt")!)) return new QuickAnswers(reader.ReadToEnd(), CultureInfo.GetCultureInfo(culture));
    }

    [Theory]
    [InlineData("25*4", "100")] [InlineData("25 x 4", "100")] [InlineData("1+2*3", "7")] [InlineData("(1+2)*3", "9")] [InlineData("2^3^2", "512")] [InlineData("-3 + 5", "2")]
    [InlineData("0,1+0,2", "0,3")] [InlineData("10/4", "2,5")] [InlineData("1/3", "0,3333333333")] [InlineData("200 + 10%", "220")] [InlineData("20% của 500k", "100.000")]
    [InlineData("2tr - 500k", "1.500.000")] [InlineData("1tr5*2", "3.000.000")] [InlineData("1.500*2", "3.000")] [InlineData("1.234.567+1", "1.234.568")] [InlineData("1.5*2", "3")]
    [InlineData("50%", "0,5")] [InlineData("3 tỷ : 3", "1.000.000.000")] [InlineData("12345678*98765432", "1.219.326.221.002.896")] [InlineData("0-5", "-5")]
    public void Sums(string query, string result) => Assert.Equal("= " + result, Answers().Sum(query)?.Title);

    [Fact]
    public void NumbersAreReadTheWayTheComputerWritesThem()
    {
        Assert.Equal("3000", Answers().Sum("1.500*2")?.Copy);
        Assert.Equal("= 3,000", Answers("en-US").Sum("1,500*2")?.Title);
        Assert.Equal("= 3", Answers("en-US").Sum("1.500*2")?.Title);
        Assert.Equal("= 1,235.5", Answers("en-US").Sum("1,234.5+1")?.Title);
    }

    [Theory]
    [InlineData("")] [InlineData("2024")] [InlineData("báo cáo")] [InlineData("25*")] [InlineData("(1+2")] [InlineData("1/0")] [InlineData("2026-12-24")] [InlineData("24/12/2026")] [InlineData("2026-12")]
    [InlineData("baitap3")] [InlineData("a+b")] [InlineData("1.2.3+1")] [InlineData("1,2,3")] [InlineData("*")] [InlineData("500k")] [InlineData("v1.2")]
    public void WhatIsNotASum(string query) => Assert.Null(Answers().Sum(query));

    [Theory]
    [InlineData("100 usd", "100 USD VND")] [InlineData("$100", "100 USD VND")] [InlineData("100$", "100 USD VND")] [InlineData("usd 100", "100 USD VND")] [InlineData("100usd sang eur", "100 USD EUR")]
    [InlineData("100 đô", "100 USD VND")] [InlineData("500k sang usd", "500000 VND USD")] [InlineData("1tr5 đồng", "1500000 VND USD")] [InlineData("500000đ", "500000 VND USD")]
    [InlineData("20 bảng anh to yên", "20 GBP JPY")] [InlineData("3*5 euro", "15 EUR VND")] [InlineData("50 usd vnd", "50 USD VND")] [InlineData("5 tr sang đô úc", "5000000 VND AUD")] [InlineData("1.200 yên nhật", "1200 JPY VND")]
    public void Money(string query, string exchange) => Assert.Equal(exchange, Answers().ExchangeOf(query)?.ToString());

    [Theory]
    [InlineData("")] [InlineData("100")] [InlineData("usd")] [InlineData("100 usd usd")] [InlineData("100 file")] [InlineData("báo cáo 100 trang")] [InlineData("0 usd")]
    [InlineData("vnd 5 vnd")] [InlineData("do an 2")] [InlineData("100 usd nhanh")]
    public void WhatIsNotMoney(string query) => Assert.Null(Answers().ExchangeOf(query));

    [Fact]
    public void MoneyIsTurnedByTheTable()
    {
        var table = ExchangeRates.Parse("{\"result\":\"success\",\"time_last_update_unix\":1797984151,\"rates\":{\"USD\":1,\"VND\":26000,\"JPY\":1.5e2}}")!;
        QuickAnswer? Turn(double amount, string from, string to) => Answers().Answer(new Exchange { Amount = amount, From = from, To = to }, table, "hôm nay");
        Assert.Equal("2.600.000 VND", Turn(100, "USD", "VND")!.Title);
        Assert.Equal("2600000", Turn(100, "USD", "VND")!.Copy);
        Assert.Equal("15.000 JPY", Turn(100, "USD", "JPY")!.Title);
        Assert.Equal("3,85 USD", Turn(100_000, "VND", "USD")!.Title);
        Assert.Equal("1 USD = 26.000 VND", Turn(100_000, "VND", "USD")!.Facts[0].value);
        Assert.Null(Turn(1, "USD", "EUR"));
        Assert.Null(ExchangeRates.Parse("<html>"));
        Assert.Null(ExchangeRates.Parse("{\"result\":\"error\"}"));
    }

    [Fact]
    public void Commands()
    {
        foreach (var (query, id) in new[] { ("tắt wifi", "wifiOff"), ("Tắt Wi-Fi", "wifiOff"), ("khoá máy", "lock"), ("khóa  máy ", "lock"), ("dark mode", "dark"), ("cho máy ngủ", "sleep"),
            ("tắt wifi giúp t đi", "wifiOff"), ("bật bluetooth", "bluetoothOn"), ("tăng âm lượng", "volumeUp"), ("cho nhỏ lại", "volumeDown"), ("tắt nhạc", "play"), ("bài tiếp theo", "next"), ("chụp màn hình", "screenshot"), ("ẩn hết cửa sổ", "showDesktop"),
            ("tắt nền tối", "light"), ("huỷ hẹn giờ", "timersOff"), ("mở thư mục tải về", "openDownloads"), ("dọn thùng rác", "emptyTrash"), ("tắt máy", "shutdown"), ("khởi động lại máy đi", "restart") })
        {
            var (isSure, found) = Answers().Command(query);
            Assert.True(isSure, query);
            Assert.Equal(id, found.Single().Command);
        }
        var (sure, starts) = Answers().Command("tắt");
        Assert.False(sure);
        Assert.Equal(new[] { "wifiOff", "bluetoothOff", "screenOff", "light", "mute", "play", "awakeOff", "timersOff", "shutdown" }, starts.Select(a => a.Command));
        foreach (var query in new[] { "", "ta", "báo", "wifi password", "báo cáo tắt máy", "hình ảnh lớp", "mở bài luận văn", "nhạc nền", "nhắc bài" }) Assert.Empty(Answers().Command(query).answers);
    }

    /// <summary>Thursday 24 December 2026, 13:00</summary>
    private static QuickAnswers Later()
    {
        var answers = Answers();
        answers.Now = () => new System.DateTime(2026, 12, 24, 13, 0, 0);
        answers.FindApp = (name, isOpen) => name == "zalo" ? "Zalo" : name == "google chrome" || name == "chrome" ? "Google Chrome" : name == "word" && !isOpen ? "Microsoft Word" : null;
        return answers;
    }

    private const string Google = "https://www.google.com/search?q=";

    [Theory]
    [InlineData("âm lượng 50", "volume", "50")] [InlineData("tăng âm lượng lên 80%", "volume", "80")] [InlineData("chỉnh độ sáng 30", "brightness", "30")] [InlineData("mở zalo giúp t đi", "openApp", "Zalo")]
    [InlineData("tắt chrome", "quitApp", "Google Chrome")] [InlineData("mở app Word", "openApp", "Microsoft Word")] [InlineData("mở facebook", "openSite", "https://www.facebook.com")] [InlineData("vào yt nha", "openSite", "https://www.youtube.com")]
    [InlineData("facebook.com", "url", "https://facebook.com")] [InlineData("tìm quán ăn ngon trên google", "url", Google + "qu%C3%A1n%20%C4%83n%20ngon")] [InlineData("google a&b=c", "url", Google + "a%26b%3Dc")]
    [InlineData("dịch xin chào sang tiếng anh", "url", "https://translate.google.com/?sl=auto&tl=en&text=xin%20ch%C3%A0o")] [InlineData("cài đặt âm thanh", "settings", "sound")] [InlineData("chỉnh hình nền", "settings", "personalization-background")]
    [InlineData("giữ máy thức 2 tiếng", "awake", "7200")] [InlineData("nhắc t uống nước sau 20 phút", "remind", "1200|uống nước")] [InlineData("20 phút nữa nhắc t Uống nước nhé", "remind", "1200|Uống nước")]
    [InlineData("nhắc tôi 5 phút nữa tắt bếp", "remind", "300|tắt bếp")] [InlineData("nhắc mình họp nhóm lúc 3h chiều", "remind", "7200|họp nhóm")] [InlineData("nhắc đi ngủ lúc 11h", "remind", "36000|đi ngủ")]
    [InlineData("hẹn giờ 10 phút", "remind", "600|")] [InlineData("báo thức 6h30 sáng", "remind", "63000|")]
    public void CommandsWithWords(string query, string id, string values)
    {
        var (isSure, found) = Later().Command(query);
        Assert.True(isSure);
        Assert.Equal((id, values), (found.Single().Command, string.Join("|", found.Single().Values)));
    }

    [Theory]
    [InlineData("nhắc t uống nước sau 20 phút", "Nhắc: uống nước")] [InlineData("hẹn giờ 90 phút", "Hẹn giờ 1 tiếng 30 phút")] [InlineData("còn bao nhiêu ngày nữa tới Tết", "Còn 44 ngày tới Tết Nguyên đán")]
    [InlineData("mấy ngày nữa đến 14/2", "Còn 52 ngày tới 14/02/2027")] [InlineData("còn mấy ngày tới noel", "Mai là Noel")] [InlineData("bao nhiêu ngày nữa đến 24/12", "Hôm nay là 24/12/2026")]
    public void WhatIsShown(string query, string title) => Assert.Equal(title, Later().Command(query).answers.Single().Title);

    [Fact]
    public void WhatIsOnlyOffered()
    {
        var answers = Later();
        Assert.True(answers.Command("tắt máy").answers.Single().AsksTwice);
        Assert.False(answers.Command("tắt wifi").answers.Single().AsksTwice || answers.Command("dịch vụ").isSure || answers.Command("youtube").isSure);
        Assert.Empty(answers.Command("tắt word").answers);
        Assert.Equal(Google + "m%C3%A8o", answers.WebSearch("mèo")!.Values[0]);
        Assert.Equal("báo cáo", answers.WithoutVerb("mở báo cáo giúp t"));
        Assert.Null(answers.WithoutVerb("báo cáo"));
        Assert.Equal("Visual Studio Code", QuickAnswers.Best("visual", new[] { "Visual Studio Code 2", "Visual Studio Code", "A Visual" }));
    }

    [Theory]
    [InlineData("5 km sang mile", "3,1069 mile")] [InlineData("5km ra m", "5.000 m")] [InlineData("70kg to lb", "154,3236 lb")] [InlineData("37,5 độ c sang độ f", "99,5 °F")] [InlineData("100 f sang c", "37,7778 °C")]
    [InlineData("1 inch bằng bao nhiêu cm", "2,54 cm")] [InlineData("đổi 2 cây vàng sang gam", "75 g")] [InlineData("90 phút sang giờ", "1,5 giờ")] [InlineData("5 yến ra kg", "50 kg")] [InlineData("2 gb sang mb", "2.048 MB")]
    [InlineData("5 km", null)] [InlineData("5 km sang kg", null)] [InlineData("10 m m", null)] [InlineData("km sang m", null)] [InlineData("bài 5 m", null)]
    public void Units(string query, string? title) => Assert.Equal(title, Answers().Conversion(query)?.Title);

    [Fact]
    public void QuestionsInWords()
    {
        Assert.Equal("5 km · Kilômét", Answers().Conversion("5 km sang mile")?.Subtitle);
        Assert.Equal("= 100", Answers().Sum("25*4 bằng bao nhiêu")?.Title);
        Assert.Equal("= 100", Answers().Sum("25*4=")?.Title);
        Assert.Equal("100 USD VND", Answers().ExchangeOf("100 usd là bao nhiêu tiền việt")?.ToString());
    }

    [Theory]
    [InlineData("1h30", 5400)] [InlineData("1 tieng ruoi", 5400)] [InlineData("nua tieng", 1800)] [InlineData("30s", 30)] [InlineData("25", 1500)] [InlineData("2 gio 15 phut", 8100)] [InlineData("1,5 gio", 5400)]
    [InlineData("", null)] [InlineData("phut", null)] [InlineData("5 bai", null)] [InlineData("10 phut 2 gio", null)] [InlineData("0 phut", null)] [InlineData("30 gio", null)] [InlineData("5 phut 3", null)]
    public void Durations(string text, int? seconds) => Assert.Equal((double?)seconds, QuickTimes.Duration(text));

    [Fact]
    public void ACommandThatOnlyLooksLikeOneComesAfterTheBestFiles()
    {
        var files = Enumerable.Range(0, 6).Select(i => new FoundItem { Name = "f" + i }).ToList();
        var (first, later) = (new QuickAnswer { Title = "first" }, new QuickAnswer { Title = "later" });
        Assert.Equal(new[] { "first", "f0", "f1", "f2", "f3", "later", "f4", "f5" }, FileQuery.Merge(files, new[] { first }.ToList(), new[] { later }.ToList()).Select(f => f.Name));
    }
}

public class CareTests
{
    [Fact]
    public void ABreakIsSuggestedAfterAnHourAndOnlyOnce()
    {
        var clock = new RestClock(0);
        Assert.False(clock.ShouldAsk(59));
        Assert.True(clock.ShouldAsk(61));
        Assert.False(clock.ShouldAsk(62));
        Assert.True(clock.ShouldAsk(122));
        clock.AskLater(122);
        Assert.False(clock.ShouldAsk(136));
        Assert.True(clock.ShouldAsk(137));
    }

    [Fact]
    public void ADarkScreenIsABreakWhenItLasts()
    {
        var clock = new RestClock(0);
        clock.Left(50);
        clock.Left(54);
        clock.CameBack(56);
        Assert.False(clock.ShouldAsk(115));
        Assert.True(clock.ShouldAsk(116));
        clock = new RestClock(0);
        clock.Left(50);
        clock.CameBack(52);
        Assert.True(clock.ShouldAsk(60));
        clock.CameBack(61);
        Assert.True(clock.ShouldAsk(120));
    }

    [Fact]
    public void TheBatteryIsMentionedOncePerStep()
    {
        var watch = new BatteryWatch();
        foreach (var (percent, isCharging, news) in new[] { (50, false, BatteryNews.None), (15, true, BatteryNews.None), (20, false, BatteryNews.Low), (19, false, BatteryNews.None), (9, false, BatteryNews.Low),
            (8, false, BatteryNews.None), (8, true, BatteryNews.Charged), (9, true, BatteryNews.None), (9, false, BatteryNews.Low) }) Assert.Equal(news, watch.Note((percent, isCharging)));
        Assert.Equal(BatteryNews.None, watch.Note(null));
        Assert.True(BatteryWatch.IsWeak((20, false)));
        Assert.False(BatteryWatch.IsWeak((20, true)) || BatteryWatch.IsWeak((21, false)) || BatteryWatch.IsWeak(null));
        Assert.Equal(Mood.Weak, Moods.OnSummon(0, null, null, 2, true));
    }
}
