# .NET MAUI: on Windows the badge of a ToolbarItem with a font icon is cut off

Reported as [dotnet/maui#42504](https://github.com/dotnet/maui/issues/42504).

```csharp
var item = new ToolbarItem
{
	Text = "Notes",
	IconImageSource = new FontImageSource { FontFamily = "Segoe MDL2 Assets", Glyph = "\uE70B", Color = Colors.Black, Size = 20 },
	BadgeText = "3"
};
```

The top 4 of the badge's 16 units are above the toolbar and are clipped away. A dot badge (`BadgeText = ""`) is not visible at all.
The `"3"` badge was whole on .NET MAUI 11.0.0. It is cut off on 11.0.10 and later.

| File icon (whole) | Font icon (cut off) | Font icon, badge margin 0 |
| --- | --- | --- |
| ![](pictures/file.png) | ![](pictures/font.png) | ![](pictures/workaround.png) |

The badge is magenta here so CI can measure it in a picture of the screen.

## Run it

On Windows, with the .NET MAUI Windows workload:

```sh
dotnet run
```

## Results

Badge size and visible part in screen pixels, `BadgeText = "3"` (`""` for the dot), 11.0.20:

| Case | Icon | 100% | 150% |
| --- | --- | --- | --- |
| `font` | Font the app did not register | 16 of 16 wide, **12 of 16 high** | 24 wide, **18 of 24 high** |
| `registered-font` | Font registered with `AddFont` | **12 of 16 high** | **18 of 24 high** |
| `font-dot`, `registered-font-dot` | Either, dot | **nothing visible** (4 x 4) | **nothing visible** (6 x 6) |
| `file`, `file-dot` | File (`note.svg`) | whole, drawn smaller (10.7) | whole (16) |
| `font-workaround` | Font, `InfoBadge.Margin = 0` | whole (16) | whole (24) |

CI runs (green only when every case matches):

- [11.0.20](https://github.com/TheCodeTraveler/maui-windows-font-icon-badge-cut-off-repro/actions/runs/51904989913): a bug, a control and a workaround job.
- [main, `12.0.0-ci.main.26625.7` (562b128)](https://github.com/TheCodeTraveler/maui-windows-font-icon-badge-cut-off-repro/actions/runs/51903389901): same results.
- [11.0.0 and 11.0.10](https://github.com/TheCodeTraveler/maui-windows-font-icon-badge-cut-off-repro/actions/runs/51905002909): whole on 11.0.0, cut off on 11.0.10. On 11.0.0 the unregistered font's glyph is not drawn, and its dot badge has no size.

## Why

For a font icon MAUI sets `AppBarButton.Icon`, so it puts the `InfoBadge` into the first `Grid` of the button's template (`Root`), with a margin of `0,-4,-4,0`.
The button is at the top of the toolbar, and a `Grid` named `LayoutRoot` higher up in the toolbar's visual tree is clipped to the toolbar's bounds. The badge starts 4 above that clip.

Tried with: .NET SDK 11.0.101, workload set 11.0.100.1, Microsoft.Maui.Controls 11.0.20, unpackaged, Windows Server 2025 (GitHub `windows-latest`).
The registered font is OpenSans from the .NET MAUI templates.
