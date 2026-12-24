using System.Drawing;

using Xunit;

namespace UltraLightRgb.Tests;

public sealed class ScaleColourTests
{
    [Fact]
    public void Every_offered_set_is_a_valid_setting()
    {
        foreach (var (title, colours) in Pal.ScaleSets)
            Assert.True((UserSettings.Default with { ScaleColours = colours }).Problem() is null, title);
    }

    [Fact]
    public void Colours_are_read_in_order_from_cold_to_hot()
    {
        Assert.True(Pal.TryParseColours("#0A1B2C #ffFFff #000001", out var c));
        Assert.Equal([Color.FromArgb(10, 27, 44), Color.FromArgb(255, 255, 255), Color.FromArgb(0, 0, 1)], c);
    }

    [Fact]
    public void Empty_text_keeps_the_built_in_colours()
    {
        Assert.True(Pal.TryParseColours("", out var c));
        Assert.Empty(c);
    }
}
