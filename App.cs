namespace Repro;

public static class MauiProgram
{
	public static MauiApp CreateMauiApp() => MauiApp.CreateBuilder()
		.UseMauiApp<App>()
		.ConfigureFonts(fonts => fonts.AddFont("OpenSans-Regular.ttf", "OpenSans"))
		.Build();
}

public class App : Application
{
	// CI picks the case; a plain run shows the bug
	public static string Case { get; } = Environment.GetEnvironmentVariable("REPRO_CASE") ?? "font";

	protected override Window CreateWindow(IActivationState? activationState)
	{
		UserAppTheme = AppTheme.Light;

		var badgedItem = new ToolbarItem
		{
			Text = "Notes",
			IconImageSource = CreateIcon(),
			BadgeText = Case.EndsWith("-dot") ? "" : "3",
			// A color that appears nowhere else on the screen, so the visible part of the badge can be measured in a picture
			BadgeColor = Colors.Magenta
		};

		var page = new ContentPage
		{
			Title = "Repro",
			Content = new Label { Text = Case, Margin = 20 },
			// A second item keeps the badged one away from the window's right edge
			ToolbarItems = { badgedItem, new ToolbarItem { Text = "Other" } }
		};

		var window = new Window(new NavigationPage(page)) { X = 100, Y = 100, Width = 700, Height = 450 };
		page.Loaded += async (_, _) => await Probe.Report(window, Case);

		return window;
	}

	static ImageSource CreateIcon() => Case switch
	{
		"file" or "file-dot" => "note.png",
		"font" or "font-dot" or "font-workaround" => new FontImageSource { FontFamily = "Segoe MDL2 Assets", Glyph = "\uE70B", Color = Colors.Black, Size = 20 },
		"registered-font" or "registered-font-dot" => new FontImageSource { FontFamily = "OpenSans", Glyph = "A", Color = Colors.Black, Size = 20 },
		_ => throw new ArgumentException($"Unknown case: {Case}")
	};
}
