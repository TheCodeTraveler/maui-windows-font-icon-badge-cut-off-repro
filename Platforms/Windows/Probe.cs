using System.Globalization;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Rect = Windows.Foundation.Rect;

namespace Repro;

// Only for CI: writes where WinUI put the badge and what surrounds it, to the file in REPRO_LOG
static class Probe
{
	public static async Task Report(Microsoft.Maui.Controls.Window window, string reproCase)
	{
		await Task.Delay(TimeSpan.FromSeconds(4));

		if (window.Handler?.PlatformView is not Microsoft.UI.Xaml.Window { Content: UIElement root })
		{
			throw new InvalidOperationException("No window content");
		}

		var badges = FindAll<InfoBadge>(root).ToList();

		if (reproCase is "font-workaround")
		{
			// The workaround: MAUI gives this badge a margin of 0,-4,-4,0, which puts it above the toolbar
			foreach (var badge in badges)
			{
				badge.Margin = new Microsoft.UI.Xaml.Thickness(0);
			}

			await Task.Delay(TimeSpan.FromSeconds(1));
		}

		Write($"case={reproCase} scale={Number(root.XamlRoot.RasterizationScale)} badges={badges.Count}");

		foreach (var badge in badges)
		{
			Write($"BADGE width={Number(badge.ActualWidth)} height={Number(badge.ActualHeight)} margin={badge.Margin.Left},{badge.Margin.Top},{badge.Margin.Right},{badge.Margin.Bottom} bounds={Bounds(badge, root)}");

			var depth = 0;
			for (var parent = VisualTreeHelper.GetParent(badge); parent is FrameworkElement element; parent = VisualTreeHelper.GetParent(parent))
			{
				var clip = element.Clip is RectangleGeometry geometry
					? Format(element.TransformToVisual(root).TransformBounds(geometry.Rect))
					: "none";
				Write($"ANCESTOR {++depth} {element.GetType().Name} name='{element.Name}' bounds={Bounds(element, root)} clip={clip}");
			}
		}

		Write("READY");
	}

	static IEnumerable<T> FindAll<T>(DependencyObject parent)
	{
		for (var index = 0; index < VisualTreeHelper.GetChildrenCount(parent); index++)
		{
			var child = VisualTreeHelper.GetChild(parent, index);
			if (child is T match)
			{
				yield return match;
			}

			foreach (var descendant in FindAll<T>(child))
			{
				yield return descendant;
			}
		}
	}

	static string Bounds(FrameworkElement element, UIElement root) =>
		Format(element.TransformToVisual(root).TransformBounds(new Rect(0, 0, element.ActualWidth, element.ActualHeight)));

	static string Format(Rect rect) => $"x:{Number(rect.X)},y:{Number(rect.Y)},w:{Number(rect.Width)},h:{Number(rect.Height)}";

	static string Number(double value) => value.ToString("0.##", CultureInfo.InvariantCulture);

	static void Write(string line)
	{
		if (Environment.GetEnvironmentVariable("REPRO_LOG") is string path)
		{
			File.AppendAllText(path, line + Environment.NewLine);
		}
	}
}
