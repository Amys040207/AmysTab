using System;
using System.Collections.Generic;
using System.Linq;
using AmysTab.Core;
using Xunit;

public class KeyMachineTests
{
    private const int WinKey = 0x5B, ShiftKey = 0xA0, CtrlKey = 0xA2;
    private readonly KeyMachine machine = new KeyMachine();
    private Command Press(int vk, Mods mods = Mods.Win) => machine.Handle(vk, true, mods).Command;

    [Fact]
    public void OldDefaultKeysBecomeTheNewOnes()
    {
        var shortcuts = new Shortcuts { [KeyAction.Open] = new Hotkey(Mods.Alt, Vk.Tab), [KeyAction.OpenSameApp] = new Hotkey(Mods.Ctrl, 'J') };
        shortcuts.LeaveOldDefaults();
        Assert.Equal((new Hotkey(Mods.Win, Vk.Tab), new Hotkey(Mods.Ctrl, 'J')), (shortcuts[KeyAction.Open], shortcuts[KeyAction.OpenSameApp]));
    }

    [Fact]
    public void TabCyclesAndLettingWinGoCommits()
    {
        Assert.Equal(Command.None, machine.Handle(WinKey, true, Mods.None).Command);
        var open = machine.Handle(Vk.Tab, true, Mods.Win);
        Assert.Equal((Command.Open, true), (open.Command, open.Swallow));
        Assert.True(machine.Handle(Vk.Tab, false, Mods.Win).Swallow);
        Assert.Equal(Command.Next, Press(Vk.Tab));
        Assert.Equal(Command.Previous, Press(Vk.Tab, Mods.Win | Mods.Shift));
        Assert.Equal(Command.None, machine.Handle(ShiftKey, false, Mods.Win).Command);
        var release = machine.Handle(WinKey, false, Mods.None);
        Assert.Equal((Command.Commit, false), (release.Command, release.Swallow));
        Assert.False(machine.IsOpen);
    }

    [Fact]
    public void OtherKeysPassUntouchedWhileClosed()
    {
        foreach (var (vk, mods) in new[] { ((int)'W', Mods.None), (Vk.Tab, Mods.None), (Vk.Tab, Mods.Ctrl), (Vk.Tab, Mods.Win | Mods.Ctrl), ('F', Mods.Win) })
        {
            var result = machine.Handle(vk, true, mods);
            Assert.Equal((Command.None, false), (result.Command, result.Swallow));
            Assert.False(machine.Handle(vk, false, mods).Swallow);
        }
        Assert.Equal(Command.None, machine.Handle(WinKey, false, Mods.None).Command);
    }

    [Fact]
    public void ActionKeysActOnceEvenWhenHeldDown()
    {
        Press(Vk.Tab);
        Assert.Equal(Command.Close, Press('W'));
        Assert.Equal(Command.None, Press('W'));
        machine.Handle('W', false, Mods.Win);
        Assert.Equal(Command.Close, Press('W'));
        Assert.Equal(Command.Minimize, Press('M'));
        Assert.True(machine.Handle('X', true, Mods.Win).Swallow);
    }

    [Fact]
    public void AKeyHeldWhileTheSwitcherClosesNeverReachesTheApp()
    {
        Press(Vk.Tab);
        machine.Handle(WinKey, false, Mods.None);
        Assert.True(machine.Handle(Vk.Tab, true, Mods.None).Swallow);
        Assert.True(machine.Handle(Vk.Tab, false, Mods.None).Swallow);
        Assert.False(machine.Handle(Vk.Tab, true, Mods.None).Swallow);
    }

    [Fact]
    public void SearchKeepsTheSwitcherOpenAndLetsLettersThrough()
    {
        Press(Vk.Tab);
        Assert.Equal(Command.Search, Press('F'));
        Assert.Equal(Command.None, machine.Handle(WinKey, false, Mods.None).Command);
        Assert.True(machine.IsOpen);
        Assert.False(machine.Handle('W', true, Mods.None).Swallow);
        Assert.Equal(Command.Down, Press(Vk.Down, Mods.None));
        Assert.Equal(Command.Commit, Press(Vk.Enter, Mods.None));
        Assert.False(machine.IsOpen);
    }

    [Fact]
    public void AfterReleaseCanStayOrSearch()
    {
        machine.AfterRelease = AfterRelease.Stay;
        Press(Vk.Tab);
        Assert.Equal(Command.None, machine.Handle(WinKey, false, Mods.None).Command);
        Assert.Equal(Command.None, machine.MissedRelease(Mods.None));
        Assert.Equal(Command.Next, Press(Vk.Tab, Mods.None));
        Assert.Equal(Command.Close, Press('W', Mods.None));
        Assert.Equal(Command.Cancel, Press(Vk.Escape, Mods.None));
        machine.AfterRelease = AfterRelease.Search;
        Press(Vk.Tab);
        Assert.Equal(Command.Search, machine.Handle(WinKey, false, Mods.None).Command);
        Assert.True(machine.IsOpen);
    }

    [Fact]
    public void GroupingStaysOpenAndEscGoesBack()
    {
        Press(Vk.Tab);
        Assert.Equal(Command.Group, Press('G'));
        Assert.Equal(Command.None, machine.Handle(WinKey, false, Mods.None).Command);
        Assert.Equal(Command.None, machine.MissedRelease(Mods.None));
        Assert.Equal(Command.Right, Press(Vk.Right, Mods.None));
        Assert.Equal(Command.Commit, Press(Vk.Enter, Mods.None));
        Assert.Equal(Command.None, Press('W', Mods.None));
        Assert.Equal(Command.EndGroup, Press(Vk.Escape, Mods.None));
        Assert.Equal(Command.None, machine.MissedRelease(Mods.None));
        machine.Handle(Vk.Escape, false, Mods.None);
        Assert.Equal(Command.Cancel, Press(Vk.Escape, Mods.None));
        Assert.False(machine.IsOpen);
    }

    [Fact]
    public void AClickBetweenTheTilesKeepsItOpenUntilTheKeysCycleAgain()
    {
        Press(Vk.Tab);
        Assert.False(machine.Stays);
        Assert.True(machine.Stay());
        Assert.True(machine.Stays);
        Assert.False(machine.Stay());
        Assert.Equal(Command.None, machine.Handle(WinKey, false, Mods.None).Command);
        Assert.Equal(Command.None, machine.MissedRelease(Mods.None));
        Assert.True(machine.IsOpen);
        Assert.Equal(Command.Next, Press(Vk.Tab));
        Assert.False(machine.Stays);
        Assert.Equal(Command.Commit, machine.Handle(WinKey, false, Mods.None).Command);
    }

    [Fact]
    public void ALostReleaseIsNoticed()
    {
        Assert.Equal(Command.None, machine.MissedRelease(Mods.None));
        Press(Vk.Tab);
        Assert.Equal(Command.None, machine.MissedRelease(Mods.Win));
        Assert.Equal(Command.Commit, machine.MissedRelease(Mods.None));
        Assert.False(machine.IsOpen);
    }

    [Fact]
    public void CustomKeysReplaceTheDefaults()
    {
        var keys = new Shortcuts { [KeyAction.Open] = new Hotkey(Mods.Ctrl, Vk.Space), [KeyAction.Close] = new Hotkey(Mods.None, 'X'), [KeyAction.Quit] = default };
        machine.Shortcuts = keys;
        Assert.False(machine.Handle(Vk.Tab, true, Mods.Win).Swallow);
        Assert.Equal(Command.Open, Press(Vk.Space, Mods.Ctrl));
        Assert.Equal(Command.Close, Press('X', Mods.Ctrl));
        Assert.Equal(Command.None, Press('Q', Mods.Ctrl));
        Assert.Equal(Command.Commit, machine.Handle(CtrlKey, false, Mods.None).Command);
    }

    [Fact]
    public void RecordingTakesAnyCombination()
    {
        machine.Record(true);
        Assert.Equal(Command.None, machine.Handle(WinKey, true, Mods.None).Command);
        var result = machine.Handle(Vk.Tab, true, Mods.Win);
        Assert.Equal(Command.Recorded, result.Command);
        Assert.Equal(new Hotkey(Mods.Win, Vk.Tab), result.Recorded);
        machine.Record(true);
        Assert.False(machine.Handle(Vk.Escape, true, Mods.None).Recorded.IsSet);
        Assert.False(machine.IsOpen);
    }

    [Fact]
    public void BadOrTakenKeysAreRefused()
    {
        var keys = new Shortcuts();
        Assert.Equal(Shortcuts.Problem.NeedsModifier, keys.Check(KeyAction.Open, new Hotkey(Mods.Shift, Vk.Tab), out _));
        Assert.Equal(Shortcuts.Problem.Reserved, keys.Check(KeyAction.Close, new Hotkey(Mods.None, Vk.Left), out _));
        Assert.Equal(Shortcuts.Problem.Taken, keys.Check(KeyAction.Close, new Hotkey(Mods.None, 'M'), out var owner));
        Assert.Equal(KeyAction.Minimize, owner);
        Assert.Equal(Shortcuts.Problem.Taken, keys.Check(KeyAction.Open, new Hotkey(Mods.Ctrl, 'W'), out _));
        Assert.Equal(Shortcuts.Problem.None, keys.Check(KeyAction.Open, new Hotkey(Mods.Win, Vk.Tab), out _));
        Assert.Equal(new Hotkey(Mods.Win, 65), Hotkey.Load(new Hotkey(Mods.Win, 65).Save()));
        Assert.Null(Hotkey.Load("nope"));
    }
}

public class SplitGroupTests
{
    private static readonly Box area = new Box(0, 26, 1200, 700);
    private static SplitTile Tile(long id, double x, double y, double width, double height) => new SplitTile(id, new Box(x, y, width, height));
    private static SplitTile Left(long id) => Tile(id, 0, 30, 598, 694);
    private static SplitTile Right(long id) => Tile(id, 596, 26, 604, 700);
    private static SplitTile Full(long id) => Tile(id, 0, 26, 1200, 700);
    private static string Groups(params SplitTile[] tiles) => string.Join(" ", SplitGroups.Find(tiles, new[] { area }).Select(g => string.Join("+", g.OrderBy(i => i))));

    [Fact] public void Halves() { Assert.Equal("1+2", Groups(Left(1), Right(2))); Assert.Equal("1+2", Groups(Full(3), Left(1), Right(2))); }
    [Fact]
    public void ThirdsAndQuarters()
    {
        Assert.Equal("1+2+3", Groups(Tile(1, 0, 26, 400, 700), Tile(2, 400, 26, 400, 700), Tile(3, 800, 26, 400, 700)));
        Assert.Equal("1+2+3+4", Groups(Tile(1, 0, 26, 600, 350), Tile(2, 600, 26, 600, 350), Tile(3, 0, 376, 600, 350), Tile(4, 600, 376, 600, 350)));
    }
    [Fact] public void TopmostNeighborWins() { Assert.Equal("1+2 3+4", Groups(Left(1), Right(2), Left(3), Right(4))); Assert.Equal("1+4 2+3", Groups(Right(4), Left(1), Right(2), Left(3))); }
    [Fact]
    public void LooseWindowsStayAlone()
    {
        Assert.Equal("", Groups(Left(1), Full(2)));
        Assert.Equal("", Groups(Left(1), Tile(2, 700, 200, 300, 300)));
        Assert.Equal("", Groups(Left(1), Tile(2, 500, 26, 700, 700)));
        Assert.Equal("1+2", Groups(Tile(9, 700, 200, 300, 300), Left(1), Right(2)));
    }
}

public class LayoutTests
{
    [Fact]
    public void EverySizeLooksDifferent()
    {
        var aspects = Enumerable.Repeat(1.5, 6).ToList();
        var heights = new[] { 0, 1, 2 }.Select(step => GridLayout.Fit(aspects, 1500, 800, new[] { 100, 150, 220 }[GridLayout.Step(step, 6)]).PictureHeight).ToList();
        Assert.Equal(3, heights.Distinct().Count());
        Assert.Equal(new[] { 2, 1, 0 }, new[] { 3, 8, 20 }.Select(windows => GridLayout.Step(null, windows)));
    }

    [Fact]
    public void TilesNeverOverlapAndAlwaysFit()
    {
        foreach (var count in new[] { 1, 2, 7, 20, 45 })
        {
            var grid = GridLayout.Fit(Enumerable.Range(0, count).Select(i => 0.5 + i % 5 * 0.4).ToList(), 1500, 700, 200);
            Assert.Equal(count, grid.Tiles.Count);
            Assert.True(grid.Height <= 700 && grid.Width <= 1500, $"{count}: {grid.Width}x{grid.Height}");
            for (var i = 0; i < count; i++) for (var j = 0; j < i; j++) Assert.False(grid.Tiles[i].Intersects(grid.Tiles[j]));
        }
        Assert.Empty(GridLayout.Fit(new double[0], 1500, 700, 200).Tiles);
    }

    [Fact]
    public void UpAndDownGoToTheNearestTileAndAround()
    {
        var grid = GridLayout.Fit(Enumerable.Repeat(1.5, 7).ToList(), 1500, 700, 200);
        Assert.Equal(new[] { 0, 0, 0, 0, 1, 1, 1 }, grid.Rows);
        Assert.Equal(1, grid.Rows[grid.Vertical(1, 1)]);
        Assert.Equal(1, grid.Rows[grid.Vertical(1, -1)]);
        Assert.Equal(0, GridLayout.Fit(new[] { 1.0 }, 1500, 700, 200).Vertical(0, 1));
    }

    [Fact]
    public void SearchBoxMovesBesideThePicker()
    {
        Box bounds = new Box(0, 0, 1500, 500), home = new Box(560, 22, 380, 46);
        Box? Dodge(double x, double width = 350, double y = -140) => PickerLayout.Dodge(home, new Box(x, y, width, 230), bounds);
        Assert.Equal(664, Dodge(300)!.Value.X);
        Assert.Equal(456, Dodge(850)!.Value.X);
        Assert.Equal(home, Dodge(20));
        Assert.Equal(home, Dodge(300, y: 300));
        Assert.Null(Dodge(100, 1300));
    }

    [Fact]
    public void PuppiesAreNeverCoveredOnAWideSwitcher()
    {
        var switcher = new Box(100, 400, 1500, 400);
        var layout = PuppyLayout.Fit(switcher, new Box(0, 0, 1700, 1000), 24);
        for (var x = 100.0; x <= 1250; x += 10)
        {
            var box = new Box(x, 300, 350, 230);
            var seats = layout.Avoiding(box, switcher, 250);
            var bodies = new[] { seats.Left!.Value, seats.Right }.Select(s => new Box(s.X + 20 * seats.Scale, s.Y, s.Width - 40 * seats.Scale, s.Height)).ToArray();
            Assert.DoesNotContain(bodies, b => b.Intersects(box));
            Assert.False(bodies[0].Intersects(bodies[1]));
        }
        Assert.Equal(layout.Right, layout.Avoiding(new Box(650, 300, 350, 230), switcher, 0).Right);
        Assert.Null(PuppyLayout.Fit(new Box(0, 400, 300, 200), new Box(0, 0, 1700, 1000), 24).Left);
    }

    [Fact]
    public void PuppiesStandBesideASwitcherThatReachesTheTop()
    {
        Box screen = new Box(0, 0, 1536, 864), tall = new Box(306, 60, 924, 760);
        var layout = PuppyLayout.Fit(tall, screen, 24, 140);
        Assert.True(layout.IsBeside);
        foreach (var seat in new[] { layout.Left!.Value, layout.Right })
        {
            Assert.False(seat.Intersects(tall));
            Assert.True(seat.X >= 0 && seat.Right <= 1536 && seat.Bottom <= 864);
            Assert.Equal(tall.Bottom, seat.Bottom - PuppyLayout.EdgeY * layout.Scale, 3);
        }
        Assert.False(PuppyLayout.Fit(new Box(306, 300, 924, 300), screen, 24, 140).IsBeside);
        Assert.False(PuppyLayout.Fit(new Box(60, 60, 1416, 760), screen, 24, 140).IsBeside);
    }
}

public class TextAndMoodTests
{
    [Fact]
    public void SearchIgnoresAccentsAndOrder()
    {
        Assert.True(Texts.Matches("tin nhan", "Tin nhắn - Zalo"));
        Assert.True(Texts.Matches("zalo Tin", "Tin nhắn - Zalo"));
        Assert.True(Texts.Matches("dang", "Đăng nhập"));
        Assert.False(Texts.Matches("word", "Excel"));
        Assert.Equal("Chrome + Word", Texts.GroupTitle(new[] { "Chrome", "Word" }));
        Assert.Equal("Chrome × 2", Texts.GroupTitle(new[] { "Chrome", "Chrome" }));
    }

    [Fact]
    public void MoodsMatchTheMacApp()
    {
        Assert.Equal(Mood.Happy, Moods.OnSummon(5, null, null, 12));
        Assert.Equal(Mood.Curious, Moods.OnSummon(0, 9, null, 12));
        Assert.Equal(Mood.Love, Moods.OnSummon(5, 8, 10, 12));
        Assert.Equal(Mood.Sad, Moods.OnSummon(15, 15, 10, 12));
        Assert.Equal(Mood.Sleepy, Moods.OnSummon(5, 5, 1800, 12));
        Assert.Equal(Mood.Sleepy, Moods.OnSummon(5, 5, 10, 2));
        Assert.Equal(Mood.Excited, Moods.OnMove(Moods.RecentMoves(new[] { 0, 9.0, 9.1, 9.2, 9.3, 9.4 }, 10)));
        Assert.Equal(Mood.Playful, Moods.OnMove(Moods.RecentMoves(new[] { 9.4 }, 10)));
    }
}

public class SplitLayoutTests
{
    private static readonly Box area = new Box(0, 26, 1201, 701);
    private static SplitTile Tile(long id, double x) => new SplitTile(id, new Box(x, 26, 900, 700));
    private static string Text(List<List<long>> groups) => string.Join(" ", groups.Select(g => string.Join("+", g)));
    private static Dictionary<long, Box> Places(params long[] ids) => ids.Select((id, i) => (id, i)).ToDictionary(p => p.id, p => new Box(p.i * 600, 26, 600, 700));

    [Fact]
    public void EveryLayoutFillsTheScreenAndIsRecognizedAsAGroup()
    {
        foreach (var layout in SplitLayout.All)
        {
            var frames = layout.Frames(area);
            Assert.Equal(area.Area, frames.Sum(f => f.Area));
            Assert.Equal(frames.Count, Assert.Single(SplitGroups.Find(frames.Select((f, i) => new SplitTile(i, f)), new[] { area })).Count);
        }
    }

    [Fact]
    public void AGroupMadeByHandHoldsUntilAWindowMoves()
    {
        var pins = new SplitPins();
        var tiles = new[] { Tile(1, 0), Tile(2, 600) };
        pins.Add(Places(1, 2), 0);
        Assert.Equal("1+2", Text(pins.Current(tiles, 0.1)));
        Assert.Equal("1+2", Text(pins.Current(tiles, 5)));
        Assert.Equal("1+2", Text(SplitGroups.Find(tiles, new[] { area }, pins.Current(tiles, 5))));
        Assert.Equal("", Text(pins.Current(new SplitTile[0], 6)));
        Assert.Equal("1+2", Text(pins.Current(tiles, 7)));
        Assert.Equal("", Text(pins.Current(new[] { Tile(1, 0), Tile(2, 620) }, 8)));
        Assert.Equal("", Text(pins.Current(tiles, 9)));
    }

    [Fact]
    public void AWindowThatWasMovedBeforeTheNextLookEndsTheGroup()
    {
        var pins = new SplitPins();
        pins.Add(Places(1, 2), 0);
        Assert.Equal("", Text(pins.Current(new[] { Tile(1, 0), Tile(2, 300) }, 60)));
        pins.Add(Places(1, 2), 100);
        pins.Add(Places(2, 3), 101);
        Assert.Equal("2+3", Text(pins.Current(new[] { Tile(1, 0), Tile(2, 0), Tile(3, 600) }, 102)));
        Assert.Equal("", Text(pins.Current(new[] { Tile(2, 0) }, 110)));
    }
}

public class ReleaseTests
{
    private static string Json(string tag, string url = "https://github.com/Amys040207/AmysTab/releases/download/x/AmysTab-Windows.exe", string digest = "sha256:ab12") =>
        $"{{\"tag_name\":\"{tag}\",\"author\":{{\"login\":\"x\"}},\"assets\":[{{\"name\":\"AmysTab-Mac.dmg\",\"digest\":\"sha256:00\"}},{{\"name\":\"AmysTab-Windows.exe\",\"uploader\":{{\"name\":\"y\"}},\"digest\":\"{digest}\",\"browser_download_url\":\"{url}\"}}]}}";

    [Fact]
    public void OnlyANewerVersionCounts()
    {
        var release = Release.Parse(Json("amystab-11.12.0"))!;
        Assert.Equal(("ab12", new Version(11, 12, 0)), (release.Sha256, release.Version));
        Assert.True(release.IsNewerThan(new Version(11, 11, 9, 0)));
        Assert.False(release.IsNewerThan(new Version(11, 12, 0, 0)));
        Assert.False(release.IsNewerThan(new Version(12, 0, 0, 0)));
    }

    [Fact]
    public void FilesFromElsewhereOrWithoutAChecksumAreRefused()
    {
        Assert.Null(Release.Parse(Json("amystab-12.0.0", "https://example.com/AmysTab-Windows.exe")));
        Assert.Null(Release.Parse(Json("amystab-12.0.0", digest: "")));
        Assert.Null(Release.Parse(Json("latest")));
        Assert.Null(Release.Parse("{}"));
        Assert.Null(Release.Parse("<html>"));
    }
}

public class TilePinsTests
{
    private static long[] One(char tile) => new long[] { tile };
    private static string Order(TilePins pins, string tiles) => string.Concat(pins.Order(tiles, One));

    [Fact]
    public void ADraggedTileStaysWhileTheOthersKeepFlowing()
    {
        var pins = new TilePins();
        Assert.Equal("BCAD", string.Concat(pins.Move("ABCD".ToList(), 0, 2, One)));
        Assert.Equal("BCAD", Order(pins, "ABCD"));
        Assert.Equal("DBAC", Order(pins, "DBCA"));
        Assert.Equal("DEAB", Order(pins, "DEBA"));
    }

    [Fact]
    public void EarlierDragsKeepThePlaceTheyShowAt()
    {
        var pins = new TilePins();
        var order = pins.Move("ABCD".ToList(), 3, 0, One);
        order = pins.Move(order, 3, 0, One);
        Assert.Equal("CDAB", string.Concat(order));
        Assert.Equal("CDBA", Order(pins, "BACD"));
    }

    [Fact]
    public void WithFewerWindowsAPinnedTileGoesLastAndComesBack()
    {
        var pins = new TilePins();
        pins.Move("ABCD".ToList(), 0, 3, One);
        Assert.Equal("BA", Order(pins, "AB"));
        Assert.Equal("BCDA", Order(pins, "ABCD"));
        pins.Forget(id => id == 'A');
        Assert.Equal("ABCD", Order(pins, "ABCD"));
    }

    [Fact]
    public void AGroupIsHeldByAnyOfItsWindows()
    {
        var pins = new TilePins();
        long[] Ids(string tile) => tile.Select(c => (long)c).ToArray();
        pins.Move(new[] { "AB", "C", "D" }, 0, 2, Ids);
        Assert.Equal(new[] { "C", "D", "BA" }, pins.Order(new[] { "BA", "C", "D" }, Ids));
        Assert.Equal(new[] { "C", "D", "A", "B" }, pins.Order(new[] { "A", "B", "C", "D" }, Ids));
    }
}
