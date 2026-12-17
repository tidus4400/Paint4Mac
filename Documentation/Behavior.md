# Paint behavior notes

These observations describe the Windows 95 user interface. The observer used a temporary copy of a Windows 95 guest with a 640 × 480 display. No Windows program files were inspected.

## Starting a drawing

On this guest, a new drawing is a white 640 × 480 color bitmap at 100%. The pencil is active. The primary color is black and the secondary color is white. The color box offers 28 swatches. Opaque drawing is initially off.

## Drawing and editing

The toolbox groups free-form and rectangular selection, eraser and bucket, color sampling and magnification, pencil and brush, spray and text, straight line and curve, rectangle and polygon, ellipse and rounded rectangle.

The editing controls include undo and repeat, clipboard operations, selection clearing, selecting the whole image, saving a selection to a file and inserting a file. The image controls offer horizontal and vertical flipping, quarter-turn rotations, independent stretch percentages and skew angles, inversion, clearing, and size or color attributes. Dimensions can be expressed in pixels, inches or centimeters.

## Display and files

Zoom choices are 1×, 2×, 4×, 6× and 8×. View controls include a grid, thumbnail, bitmap view, toolbox, color box, status bar and text toolbar. Colors can be edited and palettes loaded or saved.

The open dialog lists BMP and PCX. The save dialog offers monochrome, 16-color, 256-color and 24-bit BMP. This guest initially offered 256 colors. File commands also include print preview, page setup, printing and two wallpaper placement modes. Both wallpaper choices were disabled on the untitled image.

## Reproducible checks

| Setup and action | Observed result |
| --- | --- |
| Invert a white image four times and undo until disabled | Three undos are available. One inversion remains. Repeat restores an undone edit. |
| Change from 1× to 2× and then 4× | Thumbnail becomes available at 2×. The pixel grid is disabled below 4×. |
| Enlarge a 100 × 80 black bitmap to 200 × 80 with white background | The new 100 columns at the right are white. |
| Rotate that image by 90° | Output is 80 × 200 with black on top. |
| Skew a 100 × 80 image horizontally by 45° | Output is 180 × 80 with the top shifted right. |
| Skew the same original vertically by 45° | Output is 100 × 180 with the left edge shifted down. |
| Paste a 100 × 180 image onto a 50 × 50 drawing | A prompt offers to enlarge the canvas. Accepting grows the bitmap and selects the pasted area at the origin. |
| Start a new drawing after a resize | The current size and drawing tool persist. The new image uses color. |

The attributes dialog accepted a single pixel and rejected zero width. The stretch and skew dialog accepted integer percentages from 1 to 500 and angles from 0 to 89 degrees, with one skew axis at a time.

## Windows 95 tool observations

These checks used the installed Paint application in a disposable, offline Windows 95 guest with a 640 × 480 display. The observer used the toolbox, option buttons, palette, keyboard and pointer through the desktop UI. The drawings were original. Only coordinates, visible colors and outcomes are recorded here. No program internals were used.

Start with a white color drawing at 1×. Coordinates are zero-based from the canvas's upper-left pixel. Use black ink, white paper, the left button and the first line width unless stated otherwise. Clear between independent cases. For the pixel checks, move the pointer out of the image and wait for the display to settle before reading the drawing. A row such as `10:5-8,11` means black at x = 5 through 8 and 11 on row 10. Unlisted pixels are white.

| Tool | Action | Visible result |
| --- | --- | --- |
| Free selection | Fill black. Trace (5,5), (25,5), (25,10), (10,10), (10,17), (5,17). Drag (7,7) to (47,7). | The exposed white L covers x = 5–24 on rows 5–9 and x = 5–9 on rows 10–16. The notch stays black. Reversing the vertices of a slanted triangle produced the same mask. |
| Select | Repeat on black with a rectangle from (5,5) to (25,17). | White covers x = 5–25 on rows 5–17, including the last row and column. |
| Eraser | Click black with each size. Right-click (15,10) with the smallest size over black and red lines on rows 10 and 11. | The squares are 4, 6, 8 and 10 pixels wide. The initial setting is 8. Only black at x = 13–16 on row 10 turns white in the second check. |
| Fill | Outline (10,10) to (31,31), then fill inside with red. | Red stays inside the black border. Filling the interior again with sampled black makes a 21 × 21 black square. |
| Pick color | From Fill, pick the black outline and click the red interior. From Pencil, right-pick black and right-click (34,15). | Fill resumes with black ink. Pencil resumes with black paper and makes one black dot outside the square. |
| Magnifier | From Pencil or Brush at 1×, select Magnifier and click. Select it again and click in the enlarged view. Repeat with the secondary button. | The first click enlarges to 4× and the next returns to 1×. Both buttons restore the previous tool. |
| Pencil | Draw (10,10) to (30,20), then reverse on blank paper. | Both directions give 21 pixels. Row 10 includes x = 10 and 11. The last pixel is (30,20). |
| Brush | Click once per option and sweep diagonally. | The default round stamp is 4 pixels across and covers 12 pixels. Round diameters are 7, 4 and 1. Square and both diagonal tips span 8, 5 and 2. |
| Airbrush | Tap, then hold still at each setting on fresh paper. | Dots accumulate. The observed radii are 4, 8 and 12 pixels, with 4 initially selected. A tap left at most 10 distinct dots. |
| Text | Drag (10,10) to (115,56), type two lines of “hi”, switch tools and undo. | An editable box opens on the canvas with Arial 8 pt on this guest. The status shows 106 × 47. The two lines cover 46 black pixels. One undo removes both. |
| Line | Draw and reverse (10,10) to (30,20). Repeat with each of the five widths. | The thin result matches Pencil. Both caps contribute to wide strokes. A stationary width-3 mark is a five-pixel cross. |
| Curve | Hold the button from (10,30) to (70,30) and release. Bend at (40,2), then (55,60). Repeat with the same initial drag, using drags instead of clicks for the bends. | The straight preview covers x = 10–69. The first bend reaches row 9 at x = 37–43. The final curve covers 62 pixels and reaches row 39 at x = 58–61. |
| Rectangle | Drag (5,5) to (24,16). Reverse the drag on a fresh canvas. | The outline occupies x = 5–23 and y = 5–15. A single column is possible. A click and a 1 × 1 drag leave blank paper. |
| Polygon | Drag (5,5) to (25,5). Click (15,15), then return to (5,5). | 20, 30 and 40 visible pixels respectively. Hover adds no edges. Clicks alone did not start the first edge. Double-clicking the last point or switching tools also closed the triangle. A return to (7,7) closed it, while (8,5) and (5,8) did not. |
| Ellipse | Drag (5,5) to (24,16). Repeat with the other direction and widths. | The one-pixel ellipse starts with x = 11–17 on row 5. A single column leaves the canvas blank. Wide, odd-height outlines can differ by a few pixels between opposite quadrants. |
| Rounded rectangle | Use the same drag as Ellipse. | The first row is x = 10–18, a wider flat section than Ellipse. The corner stops growing on larger rectangles. |

The Magnifier options are 1×, 2×, 6× and 8×. Choosing a scale immediately changes the view and restores Pencil, even when reselecting 1× at actual size. After choosing 2×, a Magnifier canvas click returns to 1× and the next enlarges to 2×. Choosing 8×, then 1× with the option buttons, preserves 8× for the next enlargement.

With black ink and red paper, **Outline & fill** gives a black outline and a red interior. **Solid** gives a red shape. The secondary button reverses these colors. This was checked on all four closed shapes.

### Curve clicks and drags

At 1× with the thinnest pen, click and release at (10,30), then move the pointer without pressing. The canvas stays blank. Click and release at (70,30). Only x = 10–55 on row 30 turns black, a total of 46 pixels. Moving the pointer leaves the mark unchanged. A third click at (40,2) completes a 71-pixel loop on rows 18–30. A fourth click at (55,60) starts a separate curve. Escape cancels that new curve and one undo removes the loop.

The two separate clicks place the start of a loop and its first bend. To set distinct endpoints, drag with the button held as in the table above. For another loop, start and end at (5,5) and bend at (30,5) and (20,40).

Widths 2–5 produce square-ended initial lines. From (10,20) to (40,20) those lines cover 64, 99, 136 and 175 pixels respectively. The two bends were measured at (20,4) and (32,36). Switching to Pencil after the first bend or pressing Escape leaves the drawing blank.

### Initial swatches

These are RGB values in left-to-right order. Check the first eight columns by drawing Pencil strokes and saving the original drawing as a 24-bit BMP. For the last six columns, read the RGB fields in Edit Colors. The guest display has only 16 colors and reduces some colors to the same value in the saved drawing. Paint4Mac uses the full swatch values.

- Top row `000000 808080 800000 808000 008000 008080 000080 800080 808040 004040 0080ff 004080 4000ff 804000`
- Bottom row `ffffff c0c0c0 ff0000 ffff00 00ff00 00ffff 0000ff ff00ff ffff80 00ff80 80ffff 8080ff ff0080 ff8040`

### Text measurements

The two lines of “hi” above used columns 12–18 and rows 13–20 and 27–34, without gray edges. With Draw Opaque on and red paper, 4,784 more pixels were red. Paper covered x = 10–114 and y = 10–55. Reversing the drag or using the secondary button gave the same result. After typing five lines, choosing green ink and blue paper before leaving Text gave 115 green pixels and 7,655 blue pixels in a 105 × 74 area.

A click at (10,10) and a drag to (19,13) both started a 25 × 14 editable area. A wider drag to (50,14) gave 40 × 14. A taller drag to (12,50) gave 25 × 40. In a click-sized box, ten repetitions of “hi” wrapped to five lines. Pressing Enter and typing “hi” again grew the box to six lines. New lines added 14 pixels of height when needed.

### Airbrush measurements

At 1×, press and release without moving or pausing. Use 12 fresh spots, 40 pixels apart, for each size. The smallest disk gave 8–10 distinct ink pixels per tap, the middle disk 9–10 and the largest disk 10 on all 12 taps. The largest squared distances from the center were 16, 64 and 144. Two one-second holds per setting yielded 45–49, 115–127 and 146–154 distinct pixels respectively. The guest timer and random overlaps affect these counts.

### Mac adaptations and limits

Paint4Mac defaults to **Click endpoints** for Curve. Two separate clicks at (10,30) and (70,30) cover x = 10–70 inclusive and leave both bends available. The clicked endpoints stay painted. Dragging uses the Windows pen, including its omission of the last pixel at width one. Dragging away and back to the start creates a loop in either mode. Turn off **Click endpoints** to reproduce the stationary Windows click sequence above.

Paint4Mac edits text on the canvas and keeps the Mac text sheet on Option-click. The 8 pt starting size maps to 11 px at 96 pixels per inch. Font rendering uses installed Mac fonts, with Helvetica as a fallback if Arial is unavailable. The Airbrush models each tap as ten draws with replacement and repeats about 18 times per second while held. Those are inferences from the measurements. The Mac app retains extra drawing sizes, trackpad gestures, keyboard zoom, Option-drag duplication and its own interface. These observations cover specific gestures. They do not establish matching glyph pixels, a shared random spray sequence or every possible drawing.
