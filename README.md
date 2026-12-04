# Enhancement.gg — BedWars

Repository: `enhancementx/bwenhancement`

## Upload

Run `upload.bat` from the project root. It rebuilds `manifest.json` with file sizes and Adler-32 checksums, increments `version.txt`, commits and pushes the repository to `main`.

## Runtime update behavior

Run `init.lua` in the BedWars experience. Runtime files are cached under `Enhancement.gg/` on the executor's filesystem.

- The first run downloads missing files with up to 10 parallel workers.
- Later runs verify the cache and download only missing or changed files.
- When the repository version changes, checksums identify which files actually changed; unchanged images, fonts, and profiles remain cached.
- The loader reports download progress and prints a specific error if a file cannot be fetched, verified, compiled, or executed.

This makes repeat launches near-instant when the cache is intact. The first download still depends on GitHub and the executor's network speed; no remote downloader can make the initial transfer instantaneous.

## UI asset notes

UI assets live under `Enhancement.gg/ui/assets/dropdown/`. The runtime resolves local PNG/TTF assets using `getcustomasset`, `getsynasset`, or their Syn aliases. If the executor does not expose one of these APIs, images cannot be rendered even though the files downloaded successfully.

Both UI icon caches retry failed asset lookups instead of permanently storing an empty string.

## Troubleshooting

Check the executor console for `[Enhancement.gg]` messages. The bootstrap now distinguishes unsupported game, missing file APIs, failed downloads, manifest mismatches, main.lua compile errors, and BedWars source startup errors.
## Branding assets

The square `vape.png` icon uses the Enhancement emblem. The UI wordmark assets display `ENHANCEMENT` and `.gg`; their original filenames are retained so existing UI lookups continue to work.
