# Cat Regions

A calm, cross-platform cat-placement puzzle made with Flutter. Every randomly
generated puzzle has connected color regions and exactly one valid solution.

## Download and install (Windows)

1. Download **CatRegionsSetup.exe** from the
   [latest release](https://github.com/lstufgg-dotcom/meowdoku-no-ads-ver-vibe-codded-/releases/latest).
2. Run it. The game is installed with a desktop shortcut. You do not need
   Flutter or Visual Studio.

The installer is not code-signed, so Windows may show "Windows protected your
PC". If you trust this project, click **More info**, then **Run anyway**.

### Publish a new installer

Open the **Actions** tab, choose **Build installer**, and click
**Run workflow**. GitHub builds the game and publishes a new release.

## Build from source (Windows)

### Build the desktop app

Double-click **Build Windows App.bat** in this folder. It builds a release
version of the game without opening a browser. Alternatively, in PowerShell:

```powershell
flutter pub get
flutter build windows --release
```

Launch `build\windows\x64\runner\Release\cat_regions.exe`. To share the game,
copy the **entire `Release` folder**, not just the `.exe`; it needs the adjacent
DLLs and `data` folder to run.

The Windows build requires Flutter and Visual Studio's **Desktop development
with C++** workload. If Flutter reports that symlink support is required,
enable **Developer Mode** in Windows Settings under **System → Advanced → For
developers**, then build again.

### Run in a browser

To run the web version instead, use:

```powershell
flutter pub get
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7357
```

Then open `http://127.0.0.1:7357` in a browser. You can also build the web
release with the VS Code **Build Web** task or `flutter build web`.

## Play

- Choose Easy (6×6), Medium (8×8), or Hard (10×10).
- Double-click a correct square to place a paw. Tap or drag to mark squares
  with X. Auto-X marks squares ruled out by existing paws.
- Use Hint for a logical deduction. Wrong paw placements count toward the
  three-mistake limit; X marks do not.
- Undo changes the board but does not erase mistakes. Reset keeps the same
  generated puzzle; New puzzle generates another.
- Current and best win streaks and the unfinished puzzle are saved locally.

The game uses ten distinct region colors and letters on the board so region
shapes remain distinguishable without relying on color alone.

## Verify

```powershell
flutter analyze
flutter test
```

The test suite generates and checks 100 unique puzzles at each supported size.
Windows desktop builds additionally require the Visual Studio C++ desktop
workload; Android builds require the Android SDK; iOS builds require macOS and
Xcode.


QUICK NOTE:
This is 100% vibe codded, the logic behind it was created by me personally but the code was done by AI. I didn't check for bugs
and I'm going to be completely honest I have no clue what file does what. I can assure you that the file is 100% safe and it
should probably work.. IDK though.
