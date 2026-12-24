using System.Drawing;

namespace UltraLightRgb.Tests;

/// <summary>Tests that read or change the process-wide palette run one after another.</summary>
[CollectionDefinition("Palette", DisableParallelization = true)]
public sealed class PaletteCollection;

[Collection("Palette")]
public sealed class PaletteTests : IDisposable
{
    public void Dispose() => Pal.Configure(UserSettings.Default);

    private static UserSettings Scale(int alarm, int min, int max) =>
        UserSettings.Default with { AlarmC = alarm, ScaleMinC = min, ScaleMaxC = max };

    [Fact]
    public void Defaults_put_the_ends_of_the_scale_at_20_and_95_degrees()
    {
        Pal.Configure(UserSettings.Default);
        Assert.Equal(Color.FromArgb(0, 200, 255).ToArgb(), Pal.Gauge(20).ToArgb());
        Assert.Equal(Color.FromArgb(255, 60, 60).ToArgb(), Pal.Gauge(95).ToArgb());
        Assert.False(Pal.IsAlarm(84.9f));
        Assert.True(Pal.IsAlarm(85));
    }

    [Fact]
    public void Configured_scale_moves_both_ends()
    {
        Pal.Configure(Scale(80, 30, 90));
        Assert.Equal(Color.FromArgb(0, 200, 255).ToArgb(), Pal.Gauge(30).ToArgb());
        Assert.Equal(Color.FromArgb(255, 60, 60).ToArgb(), Pal.Gauge(90).ToArgb());
        // 60 degrees is the middle: a fifth of the way from green (0.45) to amber (0.7)
        Assert.Equal(Color.FromArgb(115, 222, 120).ToArgb(), Pal.Gauge(60).ToArgb());
    }

    [Fact]
    public void Own_colours_replace_the_scale_and_leave_the_alarm_alone()
    {
        Pal.Configure(Scale(85, 20, 90) with { ScaleColours = "#000000 #FFFFFF" });
        using var classic = ThemeCatalog.Create("klassik");
        using var clock = ThemeCatalog.Create("uhr");
        Assert.Equal(Color.FromArgb(0, 0, 0).ToArgb(), Pal.Gauge(20).ToArgb());
        Assert.Equal(Color.FromArgb(127, 127, 127).ToArgb(), classic.Led(LedSource.Cpu, 55).A.ToArgb());
        Assert.Equal(Pal.Alarm.ToArgb(), clock.Led(LedSource.Cpu, 86).A.ToArgb());

        Pal.Configure(UserSettings.Default);
        Assert.Equal(Color.FromArgb(0, 200, 255).ToArgb(), Pal.Gauge(20).ToArgb());
    }

    private static Color ArcStart(Renderer r)
    {
        r.Draw();
        using var frame = r.Snapshot();
        // middle of the first segments of the CPU arc: centre (W/4, 80), radius 58, 140 degrees
        double a = 140 * Math.PI / 180;
        return frame.GetPixel((int)Math.Round(Scene.W * 0.25 + 58 * Math.Cos(a)), (int)Math.Round(80 + 58 * Math.Sin(a)));
    }

    private static void AssertClose(Color expected, Color actual) =>
        Assert.True(Math.Abs(expected.R - actual.R) + Math.Abs(expected.G - actual.G) + Math.Abs(expected.B - actual.B) < 40,
            $"expected about {expected}, got {actual}");

    [Fact]
    public void Classic_arc_follows_new_colours_and_the_alarm_while_the_theme_stays_active()
    {
        Pal.Configure(UserSettings.Default);
        using var r = new Renderer(Scene.W, Scene.H, "klassik");
        r.Sample(new Readings(70, 10, 50, 10));
        AssertClose(Pal.Scale(0.02f), ArcStart(r));

        Pal.Configure(UserSettings.Default with { ScaleColours = "#C04DFF #FFFFFF" });
        AssertClose(Color.FromArgb(0xC0, 0x4D, 0xFF), ArcStart(r));

        r.Sample(new Readings(86, 10, 50, 10));
        AssertClose(Pal.Alarm, ArcStart(r));
    }

    [Fact]
    public void Every_theme_shows_the_alarm_whatever_the_scale_colours_are()
    {
        // green scale: any strong red on the display can only come from the alarm
        Pal.Configure(UserSettings.Default with { ScaleColours = "#00FF00 #00FF00" });
        foreach (string id in (string[])["klassik", "hologramm"])
        {
            Assert.Equal(0, RedPixels(id, 60));
            Assert.True(RedPixels(id, 90) > 200, id);
        }
        using var classic = ThemeCatalog.Create("klassik");
        Assert.Equal(Pal.Alarm.ToArgb(), classic.Led(LedSource.Cpu, 85).A.ToArgb());
        Assert.NotEqual(Pal.Alarm.ToArgb(), classic.Led(LedSource.Cpu, 84).A.ToArgb());
    }

    [Fact]
    public void Every_theme_turns_the_leds_to_the_alarm_colour()
    {
        Pal.Configure(UserSettings.Default);
        foreach (var (id, _, create) in ThemeCatalog.All)
        {
            using var theme = create();
            foreach (var source in Enum.GetValues<LedSource>())
            {
                Assert.True(Pal.Alarm.ToArgb() == theme.Led(source, 85).A.ToArgb(), $"{id} {source} at the threshold");
                Assert.True(Pal.Alarm.ToArgb() != theme.Led(source, 60).A.ToArgb(), $"{id} {source} below it");
            }
        }
    }

    private static int RedPixels(string theme, float temp)
    {
        using var r = new Renderer(Scene.W, Scene.H, theme);
        r.Sample(new Readings(temp, 10, temp, 10));
        r.Draw();
        using var frame = r.Snapshot();
        int n = 0;
        for (int y = 0; y < frame.Height; y++)
            for (int x = 0; x < frame.Width; x++)
                if (frame.GetPixel(x, y) is { R: > 200, G: < 80, B: < 80 }) n++;
        return n;
    }

    [Fact]
    public void Configured_alarm_threshold_applies()
    {
        Pal.Configure(Scale(75, 20, 95));
        Assert.False(Pal.IsAlarm(74.9f));
        Assert.True(Pal.IsAlarm(75));
    }

    [Fact]
    public void Themes_use_the_configured_alarm_colour()
    {
        Pal.Configure(Scale(75, 20, 95));
        using var split = ThemeCatalog.Create("split");
        Assert.Equal(Pal.Alarm.ToArgb(), split.Led(LedSource.Cpu, 76).A.ToArgb());
        Assert.NotEqual(Pal.Alarm.ToArgb(), split.Led(LedSource.Cpu, 74).A.ToArgb());
    }
}
