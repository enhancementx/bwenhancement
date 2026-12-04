# Enhancement.gg

Repository: https://github.com/enhancementx/bwenhancement  
Maintainer: `enhancementx`

## Repository layout

- `init.lua` — GitHub bootstrap and version-aware downloader.
- `main.lua` — BedWars entrypoint.
- `games/bedwars.luau` — bundled BedWars source.
- `manifest.json` — runtime files downloaded by the bootstrap.
- `version.txt` — bumped automatically by `upload.bat`.
- `ui/`, `assets/`, `dropdown/` — runtime assets and default profile data.

## Uploading changes

1. Create an empty GitHub repository named `bwenhancement` under `enhancementx`.
2. Extract this project so `upload.bat` is in the project root.
3. Install Git for Windows and sign in to GitHub through Git Credential Manager.
4. Double-click `upload.bat`.

The uploader initializes Git when needed, sets `origin` to the repository above, rebuilds `manifest.json` from every runtime file, increments `version.txt`, commits the project, and pushes the `main` branch. It does not store a GitHub token in the batch file. Do not create the remote repository with a README or license on the first upload; an empty repository avoids unrelated-history push conflicts.

## Loader URL

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/enhancementx/bwenhancement/main/init.lua", true))()
```

The bootstrap compares the remote version with the local copy, downloads the manifest files when the version changes, and then starts the local `main.lua`.

## Source note

The supplied archive did not contain a license file. Confirm the applicable permissions and include the appropriate license/attribution before redistributing this repository publicly.
