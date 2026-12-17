# Paint4Mac user guide

[Install](../README.md#installation) · [Quick start](../README.md#quick-start) · [Tools](#drawing-tools) · [Colors](#colors-and-palettes) · [Selections](#selections-and-pasting) · [Resize](#canvas-size-and-transforms) · [Zoom](#zoom-and-navigation) · [Files](#files-and-printing) · [Shortcuts](#keyboard-shortcuts)

Paint4Mac starts with a white 640 × 480 canvas and the Pencil selected. Use the toolbox on the left, the options for the current tool at the top and the color swatches at the bottom. The status bar shows a tip for the active tool and the pointer’s pixel coordinates.

**File → New** starts a blank color drawing with your current canvas dimensions and tool. **File → Open…** replaces the drawing in the same window. If you have unsaved edits, choose **Save**, **Don’t Save** or **Cancel**. Reopening the current file from Finder keeps your edits, selection and undo history.

## Drawing tools

Click a tool to see its options in the top bar. Use **View** to show a hidden toolbox, color box or status bar.

| Tool | How to use it |
| --- | --- |
| Pencil | Drag to draw a one-pixel line. |
| Brush | Choose a size and a Round, Square, Slash or Backslash tip, then drag. |
| Airbrush | Choose the spray size. Hold the button down to build up color or drag to spread it. |
| Eraser | Drag to paint with the background color. Right-drag to replace only pixels that match the foreground color. |
| Fill | Click inside a closed outline to fill the connected area of matching color. If the color escapes, undo and check for a gap. |
| Pick color | Click to use a pixel’s color as the foreground, or right-click to use it as the background. Paint4Mac returns to your previous tool. |
| Line | Drag between the endpoints. Hold Shift to constrain the direction. |
| Curve | Drag a straight line between the endpoints. Drag once to bend it and a second time to finish the curve. |
| Rectangle | Drag between opposite corners. Hold Shift for a square. |
| Rounded rectangle | Drag to draw a box with rounded corners. Hold Shift for equal sides. |
| Ellipse | Drag to set the bounding box. Hold Shift for a circle. |
| Polygon | Click each corner, then double-click the last corner to close the shape. |
| Text | Click the upper-left corner for the text. Type in the sheet, expand **Text Toolbar** for font options, then choose **Insert** or press **⌘Return**. |
| Select | Drag a rectangle around an area. |
| Free selection | Trace around the part of the image you want to keep. Release to close the outline. |
| Magnifier | Click a point to zoom in or right-click to zoom out. |

For a closed shape, choose **Outline** for a border, **Outline & fill** for a foreground border and background interior, or **Solid** to fill with the foreground color.

Text becomes pixels when you insert it. To change it immediately, undo the insertion and enter the text again.

## Colors and palettes

- **Ink** is the foreground color. Click a swatch to choose it.
- **Paper** is the background color. Right-click or Control-click a swatch to choose it. Click the arrows between the two colors to swap them.
- Drag with the right mouse button to use Paper with the Pencil or Brush.
- Double-click a swatch to edit it, then choose **Use Color**. In color mode, **Colors → Load Colors…** loads up to the first 28 swatches from a Windows RIFF palette. **Colors → Save Colors…** writes the displayed swatches to a `.pal` file.

Choose **Image → Attributes… → Black and white** to convert the drawing. The swatches become fixed black-and-white patterns. Use **Undo** to recover the original colors after conversion.

## Selections and pasting

Use **Select** to drag a rectangle from one corner to the opposite corner.

With **Free selection**, hold the mouse button and trace around the pixels you want. The dashed line follows your pointer. Release to connect the last point to the first. The outline follows the selected pixels, including any bends in the shape.

To move an L-shaped selection, grab either arm of the L. Dragging in the empty corner starts a new selection. Press Escape during a drag to cancel it.

| Task | Action |
| --- | --- |
| Move | Drag inside the selection. |
| Duplicate | Hold Option as you start dragging inside the selection. |
| Keep the placement | Press Return to finish the selection. |
| Clear the selection | Press Delete or choose **Edit → Clear Selection**. |
| Export just the selection | Choose **Edit → Copy To…** and save a new file. The original drawing stays open with its save status unchanged. |
| Insert a file into the drawing | Choose **Edit → Paste From…**, then choose the file and click **Insert**. |

When you copy or cut a free selection and paste it in Paint4Mac, pixels outside the outline stay untouched even with **Draw Opaque** on. **Copy To…** fills that space with the Paper color in the exported file.

Pasted images start in the upper-left corner. Drag the selection into place. For an image larger than the canvas, **Enlarge** expands the drawing, **Keep Size** clips the parts outside it and **Cancel** leaves the drawing alone.

### Keep or skip the background

By default, moving or pasting a selection skips pixels matching **Paper**. To copy a drawing on a white background onto a colored area, set Paper to white and leave **Image → Draw Opaque** off. To include the white pixels, turn it on before moving or pasting. The setting also adds a background behind inserted text.

## Canvas size and transforms

| Goal | Command | Result |
| --- | --- | --- |
| Add space or crop | **Image → Attributes…** (⌘E) | Keeps the top-left corner fixed. Smaller dimensions crop the right or bottom edge. Extra space uses Paper. |
| Scale the drawing | **Image → Stretch and Skew…** | Sets horizontal and vertical stretch independently from 1% to 500%. Use the same percentage for both to keep the proportions. |
| Slant a drawing | **Image → Stretch and Skew…** | Skews horizontally or vertically by 0° to 89°. Leave both stretch values at 100% to keep the original scale. |
| Mirror or turn | **Image → Flip Horizontal**, **Flip Vertical** or **Rotate** | Flips the pixels or rotates them clockwise by 90°, 180° or 270°. |
| Invert the colors | **Image → Invert Colors** (⌘I) | Reverses each color. Black becomes white and white becomes black. |

Stretch, skew, flip, rotate and invert apply to the active selection. To transform the whole drawing, press Return to finish any selection first.

To make a **320 × 240 copy of a 640 × 480 image**, open **Stretch and Skew…**, enter **50** in both percentage fields, leave skew at **0°** and click **Apply**. Use **Save As…** to give the smaller image a new name.

Canvas dimensions use pixels, inches or centimeters at 96 pixels per inch. Each side must be between 1 and 32,768 pixels, with at most 33,554,432 pixels in total.

## Zoom and navigation

Choose **100%, 200%, 400%, 600% or 800%** in the top bar, use the Magnifier or press **⌘=** and **⌘−** to step through the levels. **⌘0** returns to actual size. Zoom changes only the view.

- Scroll to pan when the image is larger than the visible area.
- Choose **View → Thumbnail** above 100% to keep the whole picture in sight.
- At 400% or higher, choose **View → Show Grid** (⌘G) to see pixel boundaries. The grid stays out of saved files.
- Choose **View → View Bitmap** (⌘F) to hide the editor controls. Click or press Escape to return.

### Mouse and trackpad

Point at the part of the canvas you want to inspect. These gestures work with any tool in Paint4Mac 0.1.4 and later.

| Input | Zoom in | Zoom out |
| --- | --- | --- |
| Mouse | Hold ⌘ and roll the wheel up | Hold ⌘ and roll the wheel down |
| Trackpad | Spread two fingers | Pinch two fingers together |

The pixel under the pointer stays in place where the canvas edges allow it. Zooming preserves your selection and undo history.

## Files and printing

Choose **File → Save As…** (⇧⌘S) to change the filename or format. End the filename with `.png` or `.bmp` to choose the format. The color depth menu applies only to BMP.

| Format | Open | Save | Details |
| --- | --- | --- | --- |
| BMP | Yes | Yes | Use `.bmp`. The default for a new color drawing is 24-bit. Monochrome, 16-color and 256-color exports can reduce the number of colors. |
| PNG | Yes | Yes | Use `.png` for lossless storage of the current pixels. Paint4Mac flattens transparency onto white when opening a PNG. Save under a new name to preserve a transparent original. |
| PCX | Yes | No | Press ⌘S after opening a PCX to choose a new BMP or PNG destination. The source PCX stays intact. |

**File → Page Setup…** opens the macOS page settings. Choose **File → Print Preview…** to check how the drawing fits the page and **File → Print…** to print it.

## Keyboard shortcuts

⌘ is Command, ⇧ is Shift, ⌥ is Option and ⌃ is Control.

| Action | Shortcut |
| --- | --- |
| New / Open | ⌘N / ⌘O |
| Save / Save As | ⌘S / ⇧⌘S |
| Undo / Redo up to three edits | ⌘Z / ⇧⌘Z |
| Cut / Copy / Paste | ⌘X / ⌘C / ⌘V |
| Select all / Clear selection | ⌘A / Delete |
| Duplicate a selection | ⌥ + drag |
| Finish a selection / Cancel an unfinished gesture | Return / Escape |
| Insert text from the text sheet | ⌘Return |
| Canvas attributes / Invert colors | ⌘E / ⌘I |
| Zoom in / Zoom out / Actual size | ⌘= / ⌘− / ⌘0 |
| Toggle pixel grid / View bitmap | ⌘G / ⌘F |
| Toggle full screen | ⌃⌘F |
| Page setup / Print | ⇧⌘P / ⌘P |
| Close / Quit | ⌘W / ⌘Q |

[Back to Paint4Mac](../README.md)
