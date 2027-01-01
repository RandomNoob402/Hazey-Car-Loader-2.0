# Hazey Car Loader 2.1.1

One app for all your car mods: cars that replace a car from the game, extra (standalone) cars, and cars made for VISE. Turn them on and off with one click. For PC, game version 1.0.2.1, offline / single player.

**[Download Hazey Car Loader 2.1.1 (1 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader-2.0/raw/main/Hazey%20Car%20Loader%202.1.1%20%28by%20hazey%29.zip)** · older versions: [2.1](https://github.com/RandomNoob402/Hazey-Car-Loader-2.0/raw/main/Hazey%20Car%20Loader%202.1%20%28by%20hazey%29.zip) · [2.0](https://github.com/RandomNoob402/Hazey-Car-Loader-2.0/raw/main/Hazey%20Car%20Loader%202.0%20%28by%20hazey%29.zip)

**New in 2.1.1:** when a game file is in use, the app tries again by itself. If that does not work, it tells you which file it is and, if Windows knows it, which program uses it. The report for help has this too.

**New in 2.1:** standalone cars can have their own engine sound inside the game's audio. No VISE needed, it stays the same after tuning, and the card has a volume slider. Cars with VISE sound keep working next to it.

![Hazey Car Loader](screenshot.png)

## What it does

- ON/OFF button for every car
- Drop a car in the window: a zip, an unpacked folder, a zip inside a zip, .rar or .7z (7-Zip may be needed)
- Find your game by clicking `levels.rpf` or by opening its folder. You do this once for all cars
- Own engine and gear sound for cars that have it, in the game's audio or through VISE
- Volume slider for sound in the game's audio
- Many cars together. A damaged car is left out and tells you why, the others still load
- Warns when another mod covers your car, and tells you which file it is
- Backs up your original files before it puts in a replacement car
- Also takes cars of other makers: standalone cars with an `s21car.json`, cars for VISE, and some replacement cars with their own installer. Programs inside a mod are never run or installed

## How to use

1. Download the app and unzip it
2. Close the game and the launcher, and make a copy of your save
3. Open `Hazey Car Loader.cmd`
4. Pick your launcher: click `larp.exe` or `vodka.exe`, or open its folder
5. Download a car from the lists below and drop the zip in the window, no need to unzip it
6. For a replacement car: click "Find game" and pick `levels.rpf`, then turn the car on

Coming from Hazey Car Loader 1.5, 2.0 or Hazey Standalone Loader? Pick the same game folder and launcher. Your cars show up by themselves. Use only one of the apps at a time.

More help is in [README.txt](README.txt). Making a car with sound? See [SOUND.txt](SOUND.txt).

## Standalone cars

Extra cars. They do not replace a car, and no game file on your disk is changed.

| Car | Version | Drives and sounds like | Spawn code | Download |
|---|---|---|---|---|
| BMW M2 G87 Vorsteiner | 0.2 (test version) | Cypher with its own engine sound, no VISE needed (app 2.1) | `0xED43B143A8CE580F` | [Download (7 MB)](https://github.com/RandomNoob402/cars/raw/main/addon/BMW%20M2%20G87%20Vorsteiner%20ADD-ON%200.2%20%28by%20hazey%29.zip) |
| BMW M3 CS Touring | 0.6 (test version) | Jugular | `0x09B2D002D0E18DE2` | [Download (7 MB)](https://github.com/RandomNoob402/Hazey-Standalone-Cars/raw/main/cars/BMW%20M3%20CS%20Touring%20ADD-ON%200.6%20%28by%20hazey%29.zip) |
| BMW M5 Touring (G99) | 0.6 (test version) | Jugular with optional M5 engine and gear sound | `0x237FB1DF01D48B3F` | [Download (9 MB)](https://github.com/RandomNoob402/Hazey-Standalone-Cars/raw/main/cars/BMW%20M5%20Touring%20ADD-ON%200.6%20%28by%20hazey%29.zip) · [0.5 without sound](https://github.com/RandomNoob402/Hazey-Standalone-Cars/raw/main/cars/BMW%20M5%20Touring%20ADD-ON%200.5%20%28by%20hazey%29.zip) |
| Mercedes-AMG S65 W222 | 1.0 (test version) | Schafter V12 with optional V12 + DSG sound 3.1 | `0x333933EF5F5740D8` | [Download (9 MB)](https://github.com/RandomNoob402/Hazey-Standalone-Cars/raw/main/cars/Mercedes-AMG%20S65%20W222%20-%20STANDALONE%20MET%20SOUND%203.1%20%28by%20hazey%29.zip) |

## Replacement cars

These replace a car from the game. The app keeps a backup in your game folder, in `Hazey Car Loader data`.

| Car | Version | Replaces | Spawn name | Download |
|---|---|---|---|---|
| ABT Audi RS7-R | 1.2 | Obey Animus | `animus` | [Download (22 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/ABT%20Audi%20RS7-R%20%28by%20hazey%29.zip) |
| Audi RS5 Coupe | 1.2 | Obey 8F Drafter | `drafter` | [Download (20 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Audi%20RS5%20Coupe%20%28by%20hazey%29.zip) |
| Audi RS6 Avant GT | 0.4 (early version) | Albany V-STR | `vstr` | [Download (22 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Audi%20RS6%20Avant%20GT%20%28by%20hazey%29.zip) |
| BMW M3 CS Touring | 1.3 | Jugular | `jugular` | [Download (22 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/BMW%20M3%20CS%20Touring%20%28by%20hazey%29.zip) |
| BMW M5 E39 | 1.2 | Karin Feroci | `feroci` | [Download (19 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/BMW%20M5%20E39%20%28by%20hazey%29.zip) |
| Mercedes-AMG GT Black Series | 0.1 (early version) | Bravado Banshee | `banshee` | [Download (18 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Mercedes-AMG%20GT%20Black%20Series%20%28by%20hazey%29.zip) |
| Mercedes-AMG S65 W222 | 1.3 | Benefactor Schafter V12 | `schafter3` | [Download (21 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Mercedes-AMG%20S65%20W222%20%28by%20hazey%29.zip) |
| Mercedes-AMG S65 W222 **MET SOUND** | 1.3 + V12 / DSG | Benefactor Schafter V12 | `schafter3` | [Download (23 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Mercedes-AMG%20S65%20W222%20-%20MET%20SOUND%20%28by%20hazey%29.zip) |
| Porsche 911 GT3 RS | 1.3 | Pfister Comet S2 | `comet7` | [Download (18 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Porsche%20911%20GT3%20RS%20%28by%20hazey%29.zip) |
| Volkswagen Golf R | 1.4 | Declasse Akane | `akane` | [Download (18 MB)](https://github.com/RandomNoob402/Hazey-Car-Loader/raw/main/cars/Volkswagen%20Golf%20R%20%28by%20hazey%29.zip) |

The credits of the 3D models are in the README inside each zip.

Using Real Florida Overhaul? Untick "Car badges" in its installer (Customize parts), otherwise it overwrites the S65, M5, RS5, RS7-R and M3 Touring.

Cars with a `.hzsound` file have their sound in the game's audio and do not need VISE. Custom sound in other cars needs [VISE](https://github.com/letilav0/VISE) in your launcher. Without it the car still works, with the sound of the original car.

## Is it safe?

The app does not use the internet, and you can read everything it does in [code](code):

| Folder | What it is |
|---|---|
| [code/app](code/app) | The app: the window and all work on files |
| [code/source](code/source) | The source of the small programs that load the cars. [BUILD.txt](code/source/BUILD.txt) tells you how to build them yourself |

- Standalone and VISE cars go in the `mods` folder of your launcher.
- Replacement cars change three files in your game folder (`levels.rpf`, `packs.rpf` and `ttdb_vehicles.ttpf`). "Turn all off" puts the original data back.
- A virus scanner can warn about mod loaders, because they change the game in memory.

## Problems?

In the app, click Help and tools, then "Copy report for help". Open an issue, paste it there and tell me:
- what happens exactly, with a screenshot
- which car and which version
- which other mods you use

Made by hazey. Based on [s21carloader](https://github.com/Parricidium/s21carloader) by S21 (MIT licence, see [LICENSES.txt](LICENSES.txt)).
