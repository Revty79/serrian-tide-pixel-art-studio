# Development roadmap

## Pass 2 review

The guided Character Builder, manual drawing workspace, welcome screen, and local file workflows are available for review. The current drawing engine accepts each side from 1 to 1,024 pixels. Character parts use temporary demonstration artwork.

## Pass 3 proposal

The approved target is an independent width and height of 1 through 4,096 pixels. Add 2,048 and 4,096 square presets alongside the existing presets once they pass verification. Apply the same choices to all artwork categories. Keep the current layout and expose validated sizes only after the engine can create, edit, save, and reopen them.

### Keep these controls separate

| User-facing action | Effect |
| --- | --- |
| Look closer or farther away | Changes the view. The drawn pixels and saved size stay the same. |
| Resize the drawing | Scales the actual drawn pixels across all layers. Preview the result and explain how much larger or smaller it will be. Start with nearest-neighbor scaling for clear pixel edges. |
| Change the space around the drawing | Adds transparent space or crops to the chosen edges. Let the user choose where the existing drawing sits. Ask before cutting away painted areas. |
| Choose the finished image size | Saves a scaled picture at the chosen dimensions. The editable drawing keeps its own dimensions and layers. |
| Add more detail | Means adding actual artwork. A larger copy uses more pixels to show the same artwork. |
| Set size inside a game | A future physical measurement separate from the number of pixels in a drawing or image. |

Offer the presets and independent width and height. For a large drawing, say, “This is a very large drawing. It may need more storage space, and some steps may take longer.” Prefer a notice over an extra confirmation unless an operation would crop artwork or the actual machine limit prevents a safe edit.

### Start with full images and bound the expensive operations

1. **Measure the existing code at smaller sizes first.** [The document model](../src/artwork.gd) keeps an RGBA image for every layer. It copies an entire layer at the start of a stroke and retains images in history. [The drawing view](../src/art_canvas.gd) uploads each layer as its own texture and updates the active layer's full texture during motion. The existing file format encodes every layer PNG in a single JSON document. Increasing the size constant would increase memory in each of those paths.
2. **Keep the fast small-document path.** Keep the existing full-image representation for ordinary sprites. At larger sizes, avoid allocating an image or preview texture for a fully transparent layer until it receives pixels. Track a memory budget in bytes for loaded large layers and history. Lease the image needed for an edit and retain a small working set. Start with in-memory layers and benchmark. Add an app-managed disk cache for inactive large layers if the layer tests exceed the memory budget. Cache files must survive a failed save long enough to keep active work recoverable and can be removed after a successful save or intentional discard.
3. **Record changed pixels for large edits.** Record the original and resulting pixels only in affected rectangles or fixed blocks. Cap history by bytes and let a single large fill use a bounded, compressed, or temporary-file-backed record. Store layer rename, reorder, and visibility changes as small records. Keep the existing stroke and shape math in document coordinates so operations cross internal block boundaries continuously.
4. **Limit display uploads.** Start with separate canvas-sized display textures for small documents. For large documents, try overview and visible-region composites with dirty-region tracking. Caching 256- or 512-pixel display sections is enough if full updates cause stutter or exceed the actual device's texture limits. Sample aligned source pixels and test adjacent sections at the same zoom and origin to prevent seams. Use the same view for the whole drawing. Reserve a tiled document store for cases where measured layer-cache and view costs make it necessary. [Godot 4.5 ImageTexture documentation](https://docs.godotengine.org/en/4.5/classes/class_imagetexture.html)
5. **Keep the Pass 1 reader.** Retain version 1 drawing compatibility, including order, visibility, names, selection, pixel colors, and transparency. If the JSON format exceeds the peak-memory budget for large files, add a versioned container containing a compact manifest and one lossless image per nonempty layer. Read and write layers sequentially, validate dimensions and byte counts before decoding, and keep small projects on their existing path while it performs well. Write a sibling temporary file, verify that it is complete, and replace the previous save only after success. Test interrupted writes, low disk space, and recovery. Keep the editable character format independent of drawing-file upgrades.
6. **Import and export within the same budget.** Check PNG dimensions before allocating memory. Load at most one imported full image at a time. Compose visible layers sequentially to a bounded export buffer and release work images promptly. At maximum size a full output buffer can remain practical on Windows. Consider banded composition and scanline PNG encoding only if measured peak usage makes it necessary. Offer progress and cancellation for operations that take long enough to block interaction.

### Size and verification budget

| Case | Uncompressed RGBA8 size |
| --- | ---: |
| One 1,024 × 1,024 layer | 4 MiB |
| One 2,048 × 2,048 layer | 16 MiB |
| One 4,096 × 4,096 layer or finished image buffer | 64 MiB |
| Four populated maximum-size layers | 256 MiB |
| Eight populated maximum-size layers | 512 MiB |
| Thirty-two populated maximum-size layers | 2 GiB |
| One changed 256 × 256 block with before and after pixels | 512 KiB |

These are estimates for pixels alone. A full-size CPU image and GPU copy can use about 128 MiB together. Composition, undo, texture uploads, decoding, and file buffers can increase the peak. Dense artwork can approach the listed sizes on disk, while sparse transparent files often compress well. A successful save can briefly require storage both for the previous file and its replacement. A disk-backed working set also uses temporary space.

Start profiling with a 96 MiB history target and a 256 MiB resident large-layer target, plus an explicit allowance for the active operation and output. Treat those as starting measurements for choosing limits. Test on Windows Compatibility with ordinary sprites, 2,048 and 4,096 square and rectangular drawings, transparent and dense layers, and representative multi-layer work. Include a 32-layer stress case to determine whether the existing layer count remains practical at maximum dimensions. Measure peak CPU and graphics memory, drawing latency across section edges, pan and zoom responsiveness, undo latency, import and export duration, and save and reopen duration. Compare against a Pass 1 or Pass 2 small-project baseline on the same hardware. Test large fills, canceled resizes, older-file round trips, and byte-equivalent samples from saved and exported artwork. Publish the verified hardware and layer range before advertising the new sizes.
