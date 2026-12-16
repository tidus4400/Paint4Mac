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
