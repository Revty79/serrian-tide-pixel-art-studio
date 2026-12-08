# Move or back up artwork

1. In **Artwork Library**, choose a project, collection, or the items to take with you. Choose **Move & back up → Make a portable copy**. For the entire catalog, choose **Back up this library**.
2. Choose whether to keep named revisions. Review the estimated size and choose a save location. The studio checks each file before writing and verifies the finished package.
3. Copy the package to your second computer. Open **Import artwork package** or **Restore a backup** and review the file list. Choose a separate library for a clean restore, or add copies to your current library. To reopen another library later, choose its folder under **Move & back up**.
4. Open the imported drawings and keep editing. An imported item has a new catalog identity and its own file. Export a new portable package to take back. Existing project artwork remains available.

The portable file contains the eligible artwork files you linked, the included projects and collections, preferences, named revisions you selected, and related portable metadata. A standalone imported reference picture can be registered and packaged. Drawing reference layers, placed assembly artwork, animation frames and specialized collection data also travel inside their existing editable formats. Linked pictures transfer as individual image files. For a folder of finished sprites with timing and other game companions, use Export selected. Credentials, usage allowance, model weights, installed runtimes, hardware settings, caches, and unrelated files stay outside the package. Install the models you want on each computer using that computer's **Offline AI** screen. [Offline AI model transfer](pass-4b-completion.md)

## On-disk format

Both `.pixelpack` and `.pixelbackup` use version 1 of the same binary container. The first eight bytes are ASCII `PXPACK1\n`. The next four bytes are an unsigned little-endian byte count for a UTF-8 JSON header. The header is followed by each file byte-for-byte in the order of its `files` records. Each record gives a generated name, byte length, and SHA-256. The JSON contains the package kind, creation date, and versioned catalog metadata including `records`, `projects`, `collections`, and `profiles`.

File entries have a generated hexadecimal identity and an allowed artwork extension. No directory paths or executable files are extracted. The reader checks total size and per-file sizes, validates all names and hashes, and confirms the correspondence between records and payloads. Restoration extracts into a newly named directory and saves catalog organization only after the artwork can be recognized. Files with the same source identity become independent catalog entries on either import strategy. Built-in assembly and artwork formats keep their internal placement relationships and editable pixels.

Practical limits are 3 GiB of total artwork payload, 336 MiB per file, and at most 12,000 file entries. The library uses a 32 MiB metadata budget. Select fewer files or omit revisions when a transfer would cross those limits.

```powershell
python tests/verify_artwork_package.py portable '<project>.pixelpack'
python tests/verify_artwork_package.py portable '<backup>.pixelbackup'
```
