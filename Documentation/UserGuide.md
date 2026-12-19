# Paint4Mac user guide

[Install](../README.md#installation) · [Quick start](../README.md#quick-start) · [Tools](#drawing-tools) · [Colors](#colors-and-palettes) · [Selections](#selections-and-pasting) · [Resize](#canvas-size-and-transforms) · [Zoom](#zoom-and-navigation) · [Files](#files-and-printing) · [Shortcuts](#keyboard-shortcuts)

Paint4Mac starts with a white 640 × 480 canvas and the Pencil selected. Use the toolbox on the left, the options for the current tool at the top and the color swatches at the bottom. The status bar shows a tip for the active tool and the pointer’s pixel coordinates.

**File → New** starts a blank color drawing with your current canvas dimensions and tool. **File → Open…** replaces the drawing in the same window. If you have unsaved edits, choose **Save**, **Don’t Save** or **Cancel**. Reopening the current file from Finder keeps your edits, selection and undo history.

## Legacy Mode

Choose **View → Legacy Mode** to switch from the default Mac layout to a Windows 95-style workspace. Choose the same command again in either menu bar to switch back. Finish any stroke, text box or open dialog first. Paint4Mac remembers your choice after you quit. Your drawing, current tool, selection, zoom and undo history stay in the same window.

- Pick a tool in the two-column toolbox. Choose its settings directly below the tools. For shapes, choose the border width with **Line** or **Curve** first. Sizes set in the Mac layout stay active until you select a preset.
- Click a swatch for the foreground or right-click for the background. Click the overlapping samples to swap them. Double-click a swatch to edit it. The in-window **Options** menu contains the color commands and **Draw Opaque**.
- Drag a solid blue handle on the right, bottom or bottom-right edge to resize the canvas. Check the dimensions in the status bar before releasing. Shrinking crops pixels. Enlarging fills the new area with the background color. Press Escape during the drag to cancel, or **⌘Z** afterward to undo.
- Drag the title strip of **Fonts** or **Thumbnail** to move it. Use **B**, **I** and **U** to set bold, italic and underline while typing. Press **⌘Return** to insert the text or Escape to cancel.
- Choose **View → Zoom → Custom…** for all five scales. **Image → Flip/Rotate…** combines the flip and rotate commands. **Help → Help Topics** lists the tools.

The toolbox and Help use the same 16 original pixel icons. The selected tool has a checkered background. The window uses Mac fonts. The macOS menu bar, Command shortcuts, file and print panels, custom color picker and system alerts still work as Mac controls. The rest of this guide uses the Mac menu names.

### Pointers in Legacy Mode

Move over the canvas to see where the next click will land. Zoom keeps the pencil, dropper, bucket, spray can, magnifying glass and crosshairs the same size on screen. The previews below disappear when the pointer leaves the drawing. They never become part of a saved image.

- **Brush** shows the shape, size and color of the next dab between the crosshair arms. The tip follows the pixel grid. Right-drag to paint with the background color.
- **Eraser** shows the background color inside a thin black square. At 800%, an 8-pixel eraser spans 64 points on screen. Right-drag still replaces only pixels matching the foreground.
- **Magnifier** outlines the next view at 100%. Click to enlarge that area. Above 100%, click to return to actual size.
- **Select** and **Free selection** show a four-way arrow over selected pixels and directional arrows over the handles. An empty part of a free-form selection keeps the crosshair.
- **Text** starts with a crosshair. Inside an active box you get the text cursor. Drag the four-way arrow on the border to move the box or a handle to resize it.

## Drawing tools

Click a tool to see its options in the top bar. Use **View** to show a hidden toolbox, color box or status bar.

| Tool | How to use it |
| --- | --- |
| Pencil | Drag to draw a one-pixel line. With Shift held, the first movement locks the stroke horizontally, vertically or diagonally. |
| Brush | Choose a size and a Round, Square, Slash or Backslash tip, then drag. |
| Airbrush | Choose a radius. The small, medium and large reference sprays use 4, 8 and 12 px. Hold the button down to build up color or drag to spread it. |
| Eraser | Drag to paint with the background color. Right-drag to replace only pixels that match the foreground color. |
| Fill | Click inside a closed outline to fill the connected area of matching color. If the color escapes, undo and check for a gap. |
| Pick color | Click to set Ink or right-click to set Paper. Drag to preview the color and release on the pixel you want. Paint4Mac returns to your previous tool. |
| Line | Drag between the endpoints. Hold Shift to constrain the direction. |
| Curve | Click once at each endpoint or drag a straight line. Click or drag once for each of the two bends. Escape or switching tools before the second bend discards the preview. |
| Rectangle | Drag between opposite corners. Hold Shift for a square. |
| Rounded rectangle | Drag to draw a box with rounded corners. Hold Shift for equal sides. |
| Ellipse | Drag to set the bounding box. Hold Shift for a circle. |
| Polygon | Drag the first edge at least three pixels along one axis, then click each corner. Shift constrains each edge. Switching mouse buttons between corners swaps the colors of the whole shape. Double-click the last corner or return to the start to close it. |
| Text | Click or drag a box and type on the canvas. Click outside it, switch tools or press **⌘Return** to insert the text. Escape cancels. |
| Select | Drag a rectangle around an area. |
| Free selection | Trace around the part of the image you want to keep. Release to close the outline. |
| Magnifier | Click a point to switch between 100% and the last enlargement, initially 400%. Either button works. Use the Magnifier buttons for 1×, 2×, 6× or 8×. Each action restores your previous tool. |

With **Curve**, the first click marks the start. The second draws a line through both clicked pixels. The status bar shows which step comes next. To draw a loop, drag away and back to the start before releasing.

While drawing, press the other mouse button or Escape before releasing to cancel the gesture. Shift constrains straight lines to 45° increments. For squares and circles, Shift uses the shorter side of the drag.

For a closed shape, choose **Outline** for a border, **Outline & fill** for a foreground border and background interior, or **Solid** to fill with Paper, the background color. Right-drag swaps the two colors. For rectangles and ellipses, the larger x and y coordinates sit just outside the shape.

### Moving and resizing text

While typing in either layout, move the pointer over the box to see what you can drag.

- **Four-way arrow on the border** — Drag between the squares to move the whole box. The text moves with it and keeps its wrapping. Moving up from the bottom of the canvas can reveal lines that were cut off.
- **Two-way arrow on a square** — Drag a side handle to change the width or height. Drag a corner to change both. The arrow shows the direction. Text wraps to the new width and the box grows to fit extra lines up to the image edge.
- **I-beam inside the box** — Click to place the insertion point or drag to select text.

Moving or resizing keeps your text selection. Press **Esc** during a drag to restore the previous box and keep typing. Outside a drag, **Esc** discards the draft.

Use **View → Text Toolbar** for fonts and sizes. Change Ink or Paper while typing to recolor the box. The box previews the lettering at the drawing’s resolution. Zooming in enlarges the same pixels and keeps the line breaks in place.

Click outside the box, switch tools or press **⌘Return** to insert the text. The frame and caret disappear and the lettering becomes part of the bitmap. You can no longer edit the words with the Text tool. **⌘Z** removes the entire insertion. For a separate Mac text sheet with an exact size in pixels, Option-click the canvas.

## Colors and palettes

- **Ink** is the foreground color. Click a swatch to choose it.
- **Paper** is the background color. Right-click or Control-click a swatch to choose it. Click the arrows between the two colors to swap them.
- Drag with the right mouse button to use Paper with the Pencil or Brush.
- Double-click a swatch to edit it, then choose **Use Color**. In color mode, **Colors → Load Colors…** loads up to the first 28 swatches from a Windows RIFF palette. **Colors → Save Colors…** writes the displayed swatches to a `.pal` file.

Choose **Image → Attributes… → Black and white** to convert the drawing. The swatches become fixed black-and-white patterns. Use **Undo** to recover the original colors after conversion.

## Selections and pasting

Use **Select** to drag a rectangle from one corner to the opposite corner.

Select includes both corner pixels. With **Free selection**, the trace marks the edge of the region. Hold the mouse button and trace around the pixels you want. The dashed line follows your pointer. Release to connect the last point to the first. The outline follows the selected pixels, including any bends in the shape.

To move an L-shaped selection, grab either arm of the L. Dragging in the empty corner starts a new selection. Press Escape during a drag to cancel it.

| Task | Action |
| --- | --- |
| Move | Drag inside the selection. |
| Resize | Drag an outside handle. Side handles change one dimension. Corner handles change both. |
| Stamp copies | Shift-drag inside the selection. Each pointer movement leaves a copy behind. |
| Show editing commands | Right-click or Control-click the selection. |
| Duplicate | Hold Option as you start dragging inside the selection. |
| Keep the placement | Press Return to finish the selection. |
| Clear the selection | Press Delete or choose **Edit → Clear Selection**. |
| Export just the selection | Choose **Edit → Copy To…** and save a new file. The original drawing stays open with its save status unchanged. |
| Insert a file into the drawing | Choose **Edit → Paste From…**, then choose the file and click **Insert**. |

When you copy or cut a free selection and paste it in Paint4Mac, pixels outside the outline stay untouched even with **Draw Opaque** on. **Copy To…** fills that space with the Paper color in the exported file.

Pasted images start in the upper-left corner. Drag the selection into place. For an image larger than the canvas, **Enlarge** expands the drawing, **Keep Size** clips the parts outside it and **Cancel** leaves the drawing alone.

### Keep or skip the background

By default, moving or pasting a selection skips pixels matching **Paper**. To copy a drawing on a white background onto a colored area, set Paper to white and leave **Image → Draw Opaque** off. To include the white pixels, turn it on. You can change either setting while the selection is still active and see the result immediately. Draw Opaque also adds a background behind inserted text.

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

Choose **100%, 200%, 400%, 600% or 800%** in the top bar, or press **⌘=** and **⌘−** to step through the levels. **⌘0** returns to actual size. Zoom changes only the view.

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
| Insert text from the canvas or text sheet | ⌘Return |
| Canvas attributes / Invert colors | ⌘E / ⌘I |
| Zoom in / Zoom out / Actual size | ⌘= / ⌘− / ⌘0 |
| Toggle pixel grid / View bitmap | ⌘G / ⌘F |
| Toggle full screen | ⌃⌘F |
| Page setup / Print | ⇧⌘P / ⌘P |
| Close / Quit | ⌘W / ⌘Q |

[Back to Paint4Mac](../README.md)
