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

On a white 400 × 240, 24-bit BMP at 1×, drag from (10,10) to (220,100). Type “Meet at the pier”, press Enter and type “Friday at sunset”. Compare the text while editing, after clicking outside and after saving. On the 16-color Windows 95 guest, every drawing pixel matched across all three stages, excluding the caret and frame. The saved 24-bit image contained only black and white.

| Arial size | First line, inclusive | Second line, inclusive | Line advance | Black pixels |
|---|---|---|---|---|
| 8 pt | x 12–84, y 13–22 | x 12–88, y 27–36 | 14 px | 377 |
| 16 pt | x 12–157, y 14–32 | x 13–160, y 38–56 | 24 px | 1,429 |

With the same starting point, end the drag at (60,35) for 8 pt or (110,130) for 16 pt. The lines read “Meet at”, “the pier”, “Friday at” and “sunset”. Their first ink rows were 13, 27, 41 and 55 at 8 pt and 14, 38, 62 and 86 at 16 pt. Neither wrapping nor insertion changed the ink count. With 16 pt in the original wide box and Draw Opaque on, red paper covered the remaining 17,471 pixels of the 210 × 90 interior.

### Airbrush measurements

At 1×, press and release without moving or pausing. Use 12 fresh spots, 40 pixels apart, for each size. The smallest disk gave 8–10 distinct ink pixels per tap, the middle disk 9–10 and the largest disk 10 on all 12 taps. The largest squared distances from the center were 16, 64 and 144. Two one-second holds per setting yielded 45–49, 115–127 and 146–154 distinct pixels respectively. The guest timer and random overlaps affect these counts.

### Press, drag and release checks

The second pass used three fresh offline copies of the Windows 95 guest. The observer sent keyboard and pointer input through the desktop, then read the display. Start at 1× with the settings above. Each offset below is a single pointer movement relative to the starting point unless otherwise specified. Allow the display to settle between actions. Move the pointer off the drawing before counting pixels. For held previews, exclude the 23 × 23 area covered by the pointer.

| Tool | Action | Observed result |
| --- | --- | --- |
| Pick color | Start with Pencil. Press on black at (10,25), drag to red at (25,25) and release. Repeat with the right button. | A preview follows the pointer. The palette keeps its previous colors until release. The next Pencil click with the same button paints red. Escape or the opposite button cancels sampling and leaves Pick color selected. |
| Fill | Surround a white pixel with black immediately above, below, left and right. Fill the pixel red. Also press inside a black rectangle, cross its outline and release outside. | The four diagonal whites remain white. The pressed region fills while held. The region under the release point does not fill. The opposite button cancels the fill. |
| Magnifier | With Brush active, press at (45,34), move to (327,183) and release. | Magnification changes on press to 4× around the first location. Brush resumes without a stroke. |
| Text | At 1× drag (10,10) to (10,60), type “hi” and click outside at (110,90). Repeat with Escape instead. With Brush active at 4×, try to choose Text and drag. | The outside click leaves 23 black pixels in columns 12–18 on rows 13–20. Escape leaves none. At 4× the drag still uses Brush. |
| Pencil | Hold Shift and move (20,7). Release Shift then release the mouse without moving. Repeat with (1,0) followed by (30,14) from the start. | Eight pixels along the diagonal through (7,7) in the first case. The second stays horizontal through (30,0). A first vertical motion locks vertically. Moving without Shift clears the lock. |
| Brush | Click once, then try independent moves (1,0), (2,1) and (20,7) with the default round tip. | 12, 16, 22 and 106 pixels. Shift leaves the path unchanged. |
| Eraser | Repeat on black with the default size. | 64, 72, 88 and 280 white pixels. Shift leaves the path unchanged. |
| Airbrush | Make a single jump from (50,25) to (142,40) at each size. Repeat with Shift. | Two clusters with a clean gap. No dots in columns 75–116. Holding still adds dots. The secondary button sprays the background color. |
| Line | Click (5,5) then (12,10). In separate drags with Shift held, move (24,9), (24,10), (−24,13) and (−11,−24). | Two dots. The drag endpoints are (24,0), (17,17), (−18,18) and (−17,−17) relative to the start. |
| Rectangle | Shift-drag (20,6), then try (11,20) on fresh paper. | 20 pixels in a 6 × 6 box, then 40 in an 11 × 11 box. |
| Ellipse | Repeat the Rectangle gestures. | 16 and 28 pixels in the same boxes. |
| Rounded rectangle | Repeat the Rectangle gestures. | 16 and 28 pixels. All three tools leave a blank drawing for two separate clicks or Shift-drag (20,1). |
| Polygon | Drag (15,15) to (35,15), click (35,35), then click (15,17). Repeat with black ink and red paper, using the right button on the second edge. | The last corner contributes to the closed outline, giving 62 pixels. The right button recolors both open edges red. Closing with the left button restores black. |
| Select | On black, drag from (10,10) to (28,10), (10,28) or (11,11) and press Delete. Clear between checks. | No selection in the first two cases. Four white pixels in the third. |
| Free selection | On black trace (10,10), (50,10), (50,25), (25,25), (25,50), (10,50). Drag from the empty notch (35,35) to (115,35). | The outlined box moves the L. The exposed arms turn white and the notch stays black. |

#### Drawing paths and previews

For Pencil, Brush and Eraser, jumping from (25,30) directly to (379,38) covered 355, 1,444 and 2,960 pixels in 355, 358 and 362 consecutive columns respectively. Airbrush left the middle empty. With each of these four tools, pressing the opposite button or Escape before release canceled the marks. A single undo still removed the preceding stroke.

For Shift Pencil, all offsets in a sequence are relative to the same start. A free move (5,2) then a Shift move (20,7) ended at (10,7). With Shift held, (6,6) then (−10,22) reached (22,22). The negative slope sequence (−6,6) then (−20,−8) reached (8,−8). A reversal (6,6), (2,2), (−5,−5) reached (−5,−5).

For Shift Line, (17,7), (29,12), (100,41) and (215,89) stayed horizontal. The diagonals (12,5), (70,29), (99,41) and (169,70) reached equal displacements of 8, 49, 70 and 119. At (500,207) the visible portion stayed diagonal through (288,288). The implementation infers a slope threshold of 0.414 and uses the integer mean of the absolute displacements on a diagonal.

Press at (10,10), move to (40,25), then (65,45). Each preview matched the separate drawing released there outside the cursor area. Pressing the other button during the drag canceled the drawing, including earlier Polygon edges. These are counts after release.

| Release position | Line | Rectangle | Ellipse | Rounded rectangle | Polygon first edge |
| --- | ---: | ---: | ---: | ---: | ---: |
| (40,25) | 31 | 86 | 66 | 70 | 30 |
| (65,45) | 56 | 176 | 128 | 156 | 55 |

Polygon ignores a first edge within two pixels per axis. A horizontal drag of three pixels starts an edge. Changing tools after one edge finishes the line including its last pixel. With only the edge (15,15) to (35,15), returning to (16,16) left blank paper. Returning to (15,17) or (17,17) closed a polygon with 37 or 36 pixels. With Shift, dragging (10,20) to (34,30) gave 17 pixels through (26,36). A Shift-click at (55,42) added x = 27–54 on row 37.

#### Selection controls

With either selection tool, enclose a horizontal mark at x = 15–22 on row 15. Hold Shift and drag from (15,15) through (55,15) and (95,15) to (135,15). The four marks total 32 pixels. A right drag to select opens a menu with clipboard, file and transform commands. A right click inside the selection leaves the pixels in place.

Select (21,21) through (51,51). Drag the right handle from (53,36) to (85,36). The status shows 64 × 31. An original black run at x = 31–38 on row 31 becomes x = 42–57. Dragging the top-left handle from (19,19) to (10,10) on the original gave 42 × 42. A bottom-right drag from (53,53) to (37,37) gave 16 × 16. The drag previews a box before resampling.

Move a white-centered black outline onto red. With white paper, changing Draw Opaque immediately switches the center between white and red. With Draw Opaque off, changing paper to black makes the outline disappear and the center turn white. The source hole retains the original paper color. Changing paper before the first move changes the hole. After two moves of the same selection, switching tools and undoing once restored the original position. Escape after a completed move left the pixels in place.

## Windows 95 workspace measurements

These measurements used the visible controls in a fresh offline copy of the guest at 640 × 480, 16 colors and 96 dpi. Launch Paint, maximize it above the taskbar and leave the toolbox, color box and status bar visible. The window occupies 640 × 452 pixels. Positions start at its top left. The guest dithers some colors, so color names here describe appearance.

| Area | Observed layout |
| --- | --- |
| Frame | A raised four-pixel border surrounds the window. The dark blue title strip at (4,4) is 18 pixels high. It contains a 16-pixel icon, white title starting at x = 25 and three 16 × 14 buttons at x = 584, 600 and 618, y = 6. |
| Menus | The next 20 pixels contain File, Edit, View, Image, Options and Help. Their first letters start at x = 10, 38, 68, 103, 144 and 192. The active heading has a dark blue background. Menu rows are 17 pixels high. Options groups Edit Colors, Get Colors and Save Colors above Draw Opaque. Help contains Help Topics and About Paint. |
| Toolbox | The 56-pixel strip starts at (4,42). Two columns of 25 × 25 buttons start at x = 8 and 33. Adjacent edges touch. The selected tool looks pressed and has alternating white and silver pixels behind it. A recessed 41 × 66 option box starts at (12,245). |
| Drawing area | A recessed 575 × 334 frame starts at (61,42). Its two-pixel border and three pixels of gray leave the first white pixel at (66,47). The initial drawing has 16-pixel scrollbars. Hiding Tool Box moves the drawing left 57 pixels. |
| Color box | The strip at y = 376 is 49 pixels high. Overlapping foreground and background samples sit on a checkered field. Two rows of 14 recessed 16 × 16 swatches start at (35,383). Each color fills 12 × 12 pixels. Hiding Color Box adds 49 pixels to the drawing area. |
| Status bar | Three recessed fields at y = 427 are 21 pixels high. Help text starts in the first field at x = 11. The other fields start at x = 404 and 521 and show pointer coordinates and dimensions. Selecting a tool replaces the initial help prompt with a short description. |

### Tool buttons

In another offline guest with the same display settings, start with Pencil, press and hold Brush, then release over it. Repeat with Brush selected and then with Line. At rest the button has white top and left edges and dark bottom and right edges. Holding it reverses the bevel and shifts the symbol two pixels down and right on a plain silver face. Releasing keeps the reversed bevel, changes the face to a white and silver check and leaves the symbol one pixel down and right from its resting position.

The table gives the visible width and height in pixels for each unselected symbol. They sit near the center of the button, slightly toward the upper left. The widest start four pixels in from the left. The 16 × 16 title icon has a light face, a dark lower edge and small green, yellow, red and blue accents.

The selection checker shows through the center of the Text symbol. The magnifier and the four closed shapes have opaque interiors.

| Left button | Right button |
| --- | --- |
| Free selection, 16 × 16, broken loop tapering toward the lower left | Select, 15 × 11, two-pixel black dashes separated by one-pixel gaps |
| Eraser, 14 × 11, slopes up to the right with yellow and white checks and an olive side | Fill, 16 × 14, tipped bucket with a black stream at left and teal on the right |
| Pick color, 16 × 15, dark bulb at upper right and a pool of teal below the tip | Magnifier, 15 × 16, two white glints, gray accents and a navy handle at lower right |
| Pencil, 9 × 15, steep yellow shaft with a dark red end at upper right | Brush, 9 × 16, upright olive handle above a black band and light bristles |
| Airbrush, 16 × 13, navy spray to the left of a tilted blue can | Text, 14 × 12, black serif A with a heavier right leg |
| Line, 14 × 13, black diagonal descending to the right | Curve, 6 × 15, reversed S bending right above and left below |
| Rectangle, 15 × 11, thin black outline | Polygon, 14 × 13, irregular outline with an inward corner on the right |
| Ellipse, 15 × 10, thin black outline | Rounded rectangle, 15 × 11, thin black outline |

### Options and floating controls

Brush has three columns from largest to smallest and rows for round, square, rising diagonal and falling diagonal tips. The erasers and the five line widths run from smallest to largest down the box. Airbrush puts the two smaller options side by side above the largest. Shape tools show three rectangles from outline to solid. Both selection tools and Text show opaque above transparent. The active choice has a dark blue background. Pencil and Fill leave the box empty.

Dragging a text box opens a floating toolbar with font and size lists and three buttons for bold, italic and underline. At 2×, the floating thumbnail on this guest was 120 × 120 pixels with a narrow title strip. In Attributes, press Default on a 100 × 80 drawing. The dimensions return to 640 × 480. Repeating in inches with black and white selected gives 6.67 × 5 and keeps both settings.

### Resizing the drawing

Set Attributes to 100 × 80 pixels. Both scrollbars disappear. The white area stays at (66,47), surrounded by gray. Eight three-pixel square handles sit outside the drawing. The right, bottom and bottom-right handles are solid dark blue. The other five have white centers. Dragging the top-left handle in or out, the left handle right or the top handle down leaves the drawing unchanged. Making a selection hides all eight drawing handles.

Draw a diagonal across the image. Drag the right handle from (167,87) to (140,87), then the bottom handle from (103,128) to (103,94). A dotted outline and dimensions preview each change. Release crops the drawing to 74 × 80, then 74 × 47 without a prompt. Two undos restore the diagonal in stages. Set the background to red and drag the bottom-right handle to (251,189). The new rows and columns are red and the drawing measures 185 × 142. At 2×, dragging to (301,191) gives 117 × 72. Escape during a resize cancels it.

### Canvas pointers

In another disposable guest with the same display settings, try each of the 16 tools over white at 1×, 2×, 4×, 6× and 8× using View → Zoom → Custom. Move the pointer in small steps and repeat over black and red to distinguish white edges, solid fills and inverted colors. Compare the drawing with the pointer moved away. Sizes below are visible bounds in screen pixels including white edges. The hotspot is the pointer position measured from the upper left of those bounds, starting at (0,0).

| Tool | Size and hotspot | Observed appearance |
| --- | --- | --- |
| Free selection, Select, Line, Curve, Rectangle, Polygon, Ellipse, Rounded rectangle | 21 × 21 at (10,10) | Black and white crosshair with a small gap around an inverted center dot. |
| Text before dragging | 21 × 21 at (10,10) | Same crosshair at 1×. At higher zoom, choosing Text left the previous drawing tool active. |
| Pencil | 11 × 17 at (0,16) | Black and white pencil rising steeply to the right. |
| Pick color | 16 × 16 at (0,15) | Diagonal dropper with its tip at lower left. |
| Fill | 17 × 15 at (2,14) | Tilted bucket on the right, with an inverted stream on the left. |
| Airbrush | 17 × 13 at (0,12) | Tilted can spraying inverted dots to the left. All three spray sizes use the same pointer. |
| Magnifier | 17 × 18 at (2,2) | Black and white lens with a handle extending down and right. |
| Brush | 19 × 19 at (9,9) for the arms | Black and white arms surround an open center. A solid foreground stamp shows the chosen shape and size. |
| Eraser | 4, 6, 8 or 10 pixels square at 1× | Paper color inside a one-screen-pixel black border. The default 8 × 8 square starts four pixels above and left of the target pixel at 1×. |

The fixed pointers and Brush arms follow the pointer at screen size. The Brush stamp and Eraser square align to the drawing pixel under the pointer and scale with zoom. The default Eraser measured 8, 16, 32, 48 and 64 pixels across. At 8×, with red ink and green paper over black, Brush showed red on hover and green under the pointer during a right drag.

At 1× with the next enlargement set to 8×, Magnifier also showed a 69 × 39 inverted frame. It centered on the pointer, shifted inward at the drawing's top and left edges and clipped at the right and bottom of the visible area where the drawing continued offscreen. The frame disappeared above 1×.

At 1×, drag a selection or text box from (115,66) to (246,180). The selection interior and border showed a four-way move pointer, 18 × 18 at (9,9). Text showed an inverted I-beam inside, 7 × 16 at (3,8), and an arrow on the border. Handles showed directional resize arrows.

| Handles | Selection | Text |
| --- | --- | --- |
| Left and right | 19 × 9 at (9,4) | 21 × 9 at (10,4) |
| Top and bottom | 9 × 17 at (4,8) | 9 × 20 at (4,9) |
| Corners | 13 × 13 at (6,6) | 15 × 15 at (7,7) |

### Mac adaptations and limits

Legacy Mode uses original two-tone pointers. Each measured screen pixel maps to one Mac point with a separate 2× bitmap for Retina. The shapes are independent drawings. Inverted marks sample the underlying image, excluding the grid and selection outline. The magnifier frame uses the available Mac viewport. Text keeps the crosshair at every zoom until a box opens. During editing, AppKit supplies the I-beam and the border shows the four-way move cursor to match the draggable border. The default Mac layout keeps its own pointers.

Paint4Mac keeps single-row and single-column rectangular selections, starts a new selection in a free-form notch and records one undo step per completed move. It allows text editing when zoomed in. The Mac selection menu uses the existing Mac transform commands. The reference guest sometimes lost a thin stretched mark when deselecting, even though it was visible while selected. Paint4Mac keeps the resized pixels on deselection.

In Paint4Mac, two separate Curve clicks at (10,30) and (70,30) cover x = 10–70 inclusive and leave both bends available. The clicked endpoints stay painted. Dragging uses the Windows pen, including its omission of the last pixel at width one. Dragging away and back to the start creates a loop.

Paint4Mac edits text on the canvas and keeps the Mac text sheet on Option-click. The 8 pt starting size maps to 11 px at 96 pixels per inch. Font rendering uses installed Mac fonts, with Helvetica as a fallback if Arial is unavailable. The Airbrush models each tap as ten draws with replacement and repeats about 18 times per second while held. Those are inferences from the measurements. The Mac app retains extra drawing sizes, trackpad gestures, keyboard zoom, Option-drag duplication and its own interface. These observations cover specific gestures. They do not establish matching glyph pixels, a shared random spray sequence or every possible drawing.
