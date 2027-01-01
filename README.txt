HAZEY CAR LOADER 2.1.1
Offline single player | Game 1.0.2.1 | Windows

GET STARTED
Extract the entire folder to a writable location. Close the game and launcher.
Back up your save before changing cars. Open Hazey Car Loader.cmd.
Keep older loaders closed while using this app.

FIND YOUR GAME
Click Find game. Then click the file levels.rpf, or open the folder it is in
and click Open right away. A folder above or inside the game is fine too.
You do this once: the app uses it for all kinds of cars. The launcher works
the same way: click larp.exe or vodka.exe, or open its folder.

Standalone
Choose the folder containing larp.exe or vodka.exe under Settings.
The loader also looks in common subfolders and recognises vodka-continued.exe
and vodka_continued.exe. Several launchers together? You choose one. A folder called RAMZES or InsaneRamZes is only a
place to check for a supported launcher. Other runners are unverified.
Choose Settings > Installation status to see the selected mods folder,
VISE availability and active sound packs.
Standalone cars go in the launcher's mods folder. They use their own spawn
code. If a car is saved in your garage, sell it and save before removing it.

Replacers
Select the game folder containing levels.rpf and packs.rpf. A replacer
changes the original vehicle's data in the game files. Check the donor on
the card. The app checks the game build, conflicts and original data.
Keep the Hazey Car Loader data folder with the game. It holds the backups.
For an old installation use More > Import previous backup and select
originals.dat. Restore after an interrupted change before trying again.
Use the same launcher when switching a replacement sound on or off.
Turn replacement sounds off before changing the game folder or using
another app to remove or update the car.

VISE cars
For mods by other makers with a mods/stream folder, loose model files
(.zft) or a VISE package. They need VISE with vise-vfs.asi.
The app puts only the car files in mods\stream or packages. Programs and
scripts in such a mod are never installed. The card tells you when a mod
has them. Some add-on cars do not spawn without them. Then follow the
readme of the maker.
Turning a car off moves its files to mods\hazeyloader\vise-cars.

WHAT YOU CAN ADD
Drop it in the window, use Add car, or put it in the folder cars.
A zip, an unpacked folder, or a zip with zips inside. Also .rar and .7z:
with 7-Zip installed every kind opens, without it only some. If yours does
not open, unpack it and drop the folder.
  s21car.json           standalone car
  car.dat               replacement car
  .dat, .antes          replacement cars of some other makers that come
                        with their own installer. The app reads the data
                        and never runs the installer. It makes a backup
                        and gives the car an on/off switch.
  mods/stream or .zft   VISE car
Cars from the folder cars start off. Cars you add in the window switch on,
replacement cars stay off until you turn them on.
Several cars in one zip are fine.
Not supported: cars for LNcarLoader, OpenSix, ViceHook or vicerpf only, GTA V cars, 3D models, whole
game archives (.rpf). The app tells you which one it is.
A zip update replaces the car. A changed sound pack is kept in
mods\hazeyloader\sound-backups.

A GAME FILE IS IN USE
The app waits a moment and tries again by itself. If it still cannot open the
file, it names the file and, if Windows knows it, the program that uses it.
Close that program and try again. The app never closes programs itself.
The same line is in Help and tools > Copy report for help.

MANY CARS
The app can build 50 standalone cars together. A damaged car, or two cars that
use the same names, is left out. Its card tells you why. Your other cars
still load. With more than six cars on a page you get a search box.

MIXED CARS
Another mod can put its own model over the same car of the game. The app
warns you and names the file. In Real Florida Overhaul: untick Car badges.

CUSTOM SOUND
There are two kinds. The card shows which one a car has.

In the game (standalone cars with a .hzsound file)
No VISE needed. The sound is joined with the game's own audio in memory, your
game files stay as they are. It stays the same after tuning. The Volume slider
on the card goes from 20% to 200%; 100% is how the maker made it. A change
counts from the next start of the game. Clear Custom sound for the sound of
the donor car. Several cars can have this sound together, as long as they do
not use the same sound bank. If two do, one of them gets its donor's sound and
its card tells you. A car with this sound never gets the VISE sound as well.

With VISE (cars with a SOUND or hazey-sound folder)
Requires VISE with engine_bind, vise-luau.asi and scripts/lib/audio.luau.
The app checks the launcher root, bin-test and bin. Remove duplicate manual
sound scripts for the same model before enabling managed audio.
Replacement sound is opt-in. Enable the vehicle first. Standalone sound
defaults to on for compatible packs. Clear Custom sound for stock audio.
See SOUND.txt for the optional effects and file format.

TEST STATUS
Simulated launcher layouts and sample files only. No live driving test.
Use a test installation first. Remaining issues may include launcher-specific
mod paths, timing of effects and differences in audio volume in game.

CREDITS
App by hazey. Based on s21carloader by S21. See LICENSES.txt.
Vehicle credits are available through More on each card.
