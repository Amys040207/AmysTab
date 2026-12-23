using System;
using System.Collections.Generic;
using System.Linq;
using AmysTab.Core;
using Xunit;

public class FileSearchTests
{
    private static readonly DateTime now = new DateTime(2026, 12, 23);
    private static FoundItem Item(string name, FoundKind kind = FoundKind.Other, double? daysAgo = null) => new FoundItem { Path = "C:\\a\\" + name, Name = name, Kind = kind, Modified = daysAgo is double d ? now.AddDays(-d) : (DateTime?)null };
    private static string Ranked(string query, params FoundItem[] items) => string.Join("|", FileQuery.Rank(items, query, now).Select(i => i.Name));

    [Theory]
    [InlineData("abc", "abc.vim", true)]
    [InlineData("lab", "FaceLabController.swift", true)]
    [InlineData("reader", "PDFReader.swift", true)]
    [InlineData("dang", "BáoCáoĐăng.docx", true)]
    [InlineData("3", "baitap3.docx", true)]
    [InlineData(".vim", "abc.vim", true)]
    [InlineData("port", "myreport.docx", true)]
    [InlineData("179", "1790617496914_0c9c619aa2eb5ae1686.jpg", true)]
    [InlineData("abc", "FaceLabController.swift", false)]
    [InlineData("abc", "1790616366394_ecb06a415d1abcca80c.jpg", false)]
    [InlineData("abcc", "ecb06a415d1abcca80c.jpg", false)]
    public void AMatchInAFileNameIsMeant(string query, string name, bool isMeant) => Assert.Equal(isMeant, FileQuery.IsMeant(name, FileQuery.Words(query)));

    [Fact]
    public void OnlyPlainTextGetsAGlance()
    {
        string? Glance(byte[] data) => DeepText.Glance(data, data.Length);
        var cut = System.Text.Encoding.UTF8.GetBytes("một");
        Assert.Equal("một\n    hai", Glance(System.Text.Encoding.UTF8.GetBytes("\n\nmột\r\n\thai\n")));
        Assert.Equal("m", DeepText.Glance(cut, cut.Length - 2));
        Assert.Null(Glance(new byte[] { 0x50, 0x4B, 0, 1 }));
        Assert.Null(Glance(new byte[] { 0xC3, 0x28, 0x41, 0x42, 0x43, 0x44 }));
        Assert.Null(Glance(System.Text.Encoding.UTF8.GetBytes("%PDF-1.7")));
        Assert.Null(Glance(new byte[0]));
    }

    [Fact]
    public void EveryWordMustBeInTheName()
    {
        Assert.True(FileQuery.Matches(DeepText.Fold("Báo cáo Đăng.docx"), FileQuery.Words("dang BÁO")));
        Assert.False(FileQuery.Matches("bao.docx", FileQuery.Words("bao cao")));
        Assert.False(FileQuery.Matches("bao.docx", FileQuery.Words("  ")));
    }

    [Fact]
    public void BetterMatchesComeFirst()
    {
        Assert.Equal("Đăng.txt|dang-script.txt|my-dang.txt|lidang.txt", Ranked("dang", Item("my-dang.txt"), Item("Đăng.txt"), Item("lidang.txt"), Item("dang-script.txt")));
        Assert.Equal("Notes|note new.txt|note old.txt", Ranked("note", Item("note old.txt"), Item("note new.txt", daysAgo: 1), Item("Notes", FoundKind.App)));
        var far = Item("dang.txt");
        far.IsFar = true;
        Assert.Equal("dang khoa.txt|dang.txt", Ranked("dang", far, Item("dang khoa.txt")));
    }

    [Fact]
    public void KindsAndFolders()
    {
        Assert.Equal((FoundKind.Image, FoundKind.Document, FoundKind.Folder, FoundKind.Other), (FileQuery.KindOf("a.PNG", false), FileQuery.KindOf("a.pdf", false), FileQuery.KindOf("a.pdf", true), FileQuery.KindOf("a", false)));
        Assert.True(new[] { ".git", "$RECYCLE.BIN", "node_modules", "windows", "" }.All(FileQuery.IsNoisyFolder));
        Assert.False(FileQuery.IsNoisyFolder("Tài liệu"));
        Assert.Equal(("~\\Desktop", "~", "D:\\x"), (FileQuery.ShortFolder(@"C:\Users\a\Desktop\x", @"C:\Users\a"), FileQuery.ShortFolder(@"C:\Users\a\x", @"C:\Users\a"), FileQuery.ShortFolder(@"D:\x\y", @"C:\Users\a")));
    }

    [Fact]
    public void DeepSearchKeepsTheBestNamesFirst()
    {
        var named = Enumerable.Range(0, 6).Select(i => Item(i.ToString())).ToList();
        Assert.Equal("0123i45", string.Concat(FileQuery.Merge(named, new List<FoundItem> { Item("i") }).Select(i => i.Name)));
    }

    [Fact]
    public void AccentsCountOnceTheQueryHasSome()
    {
        const string text = "Hôm nay đang mưa. Đăng ký ở đây";
        Assert.Equal("Đăng", DeepText.Find("đăng", text)?.Match);
        Assert.Equal("đang", DeepText.Find("dang", text)?.Match);
        Assert.Null(DeepText.Find("đằng", text));
        Assert.Equal("đang", DeepText.Find("đằng", text, true)?.Match);
    }

    [Fact]
    public void AMatchStartsAWordAndSoDoesTheSnippet()
    {
        Assert.Null(DeepText.Find("cat", "education"));
        var snippet = DeepText.Find("đích", "một hai ba bốn năm sáu bảy tám chín mười đích rồi")!;
        Assert.Equal(("…sáu bảy tám chín mười ", "đích", " rồi"), (snippet.Before, snippet.Match, snippet.After));
        Assert.Equal("…", DeepText.Find("abc", new string('x', 40) + " abc")!.Before);
    }

    [Fact]
    public void FoldingKeepsEveryPlace()
    {
        const string text = "Đặng Ử ß ﬁ İ 🐶 x";
        Assert.Equal(text.Length, DeepText.Fold(text).Length);
        Assert.StartsWith("dang u", DeepText.Fold(text));
        Assert.NotNull(DeepText.Find("đăng", DeepText.Squeeze("a\r\n\n đăng".Normalize(System.Text.NormalizationForm.FormD))));
    }

    [Fact]
    public void OfficeText() => Assert.Equal("Đăng A & B ", DeepText.OfXml("<w:p><w:r><w:t>Đă</w:t></w:r><w:r><w:t>ng</w:t></w:r></w:p><w:p><w:t>A &amp; B</w:t></w:p>"));

    private static SearchGroups Groups(bool filesFirst, bool windows = true, int files = 3)
    {
        var groups = new SearchGroups { FilesFirst = filesFirst, HasWindows = windows, FileCount = files };
        groups.QueryChanged();
        return groups;
    }

    [Fact]
    public void TheFirstGroupOwnsTheSelectionUnlessEmpty()
    {
        Assert.Equal((false, true, true, false), (Groups(false).IsInFiles, Groups(true).IsInFiles, Groups(false, windows: false).IsInFiles, Groups(true, files: 0).IsInFiles));
        var groups = Groups(true);
        groups.Choose(null);
        groups.FileCount = 5;
        groups.Settle();
        Assert.False(groups.IsInFiles);
    }

    [Fact]
    public void ArrowsWalkThroughBothGroups()
    {
        var groups = Groups(false);
        Assert.False(groups.Move(true, false, 6));
        Assert.False(groups.Move(false, true, 6));
        Assert.True(groups.Move(true, true, 6) && groups.IsInFiles && groups.Selected == 0);
        Assert.True(groups.Move(false, true, 6) && !groups.IsInFiles);
        groups.Choose(2);
        Assert.True(groups.Move(true, true, 6) && groups.Selected == 2);
        groups = Groups(true);
        groups.Choose(2);
        Assert.True(groups.Move(true, false, 6) && !groups.IsInFiles);
        Assert.True(groups.Move(false, true, 1) && groups.Selected == 1);
    }
}
