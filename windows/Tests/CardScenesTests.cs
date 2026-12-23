using System.Linq;
using AmysTab.Core;
using Xunit;

public class CardScenesTests
{
    [Fact]
    public void EveryBackgroundIsRead()
    {
        var scenes = CardScenes.Shared.Scenes;
        Assert.True(scenes.Count >= 12);
        Assert.Equal(scenes.Count, scenes.Select(s => s.Name).Distinct().Count());
        Assert.All(scenes, s => Assert.True(s.Strokes.Count > 20 && s.Strokes.All(k => k.Oval != null || k.Path.StartsWith("M"))));
        Assert.Contains(scenes, s => s.IsDark);
    }
}
