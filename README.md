# Enhancement.gg — BedWars

Repository: `enhancementx/bwenhancement`

## Upload

Run `upload.bat` from the project root. It rebuilds `manifest.json` (including file sizes), increments `version.txt`, commits and pushes the repository to `main`.

## Runtime update behavior

`init.lua` downloads files when the remote version changes and also repairs any missing or wrong-sized local file even when the version is unchanged. It verifies each local write before running `main.lua`.

Runtime files are stored under `Enhancement.gg/`. UI files are stored under `Enhancement.gg/ui/assets/dropdown/` and loaded through `getcustomasset` or `getsynasset`.

## UI asset troubleshooting

The bootstrap log reports whether files were downloaded/repaired. The UI source logs the exact asset path when the executor cannot resolve it. The executor must expose `getcustomasset` or `getsynasset` for local PNG/TTF files; without either API, the UI can still create text and frames, but image assets cannot be displayed.

## Notes

- `manifest.json` lists every runtime file and its byte size.
- `version.txt` is incremented by `upload.bat`.
- The Killaura timing seed is namespaced as `EnhancementGGHitregUp`; the old `CatHitregUp` global is not reused.
