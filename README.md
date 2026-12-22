![Crop Prep Planner: pick a field, line up the jobs, choose the crop](docs/images/banner.png)

# Crop Prep Planner

A Farming Simulator 25 mod for planning field work. Pick a field, mark the jobs it needs, and choose the crop you want to plant there.

It is a checklist: it does not do the field work or send AI workers, and you mark jobs as done yourself.

## Install

1. Download `FS25_CropPrepPlanner.zip` from the [latest release](https://github.com/xavlios/FS25_Crop-Prep-Planner/releases/latest).
2. Put the zip, still zipped, in your mods folder: `Documents/My Games/FarmingSimulator2025/mods`
3. Turn on **Crop Prep Planner** when you start or load a save.

Use the zip attached to the release, not GitHub's "Source code" zip. Keep its file name, because the game only accepts letters, numbers and underscores in mod names.

## Plan a field

Press **Left Shift + J** to open the planner. You can change the key in the game's controls menu.

![The planner window with a field, a crop and the job list](docs/images/planner.png)

- **Field:** opens on the field you are standing or driving on. Your own fields are listed first, with the number of jobs left to do.
- **Crop to plant:** the crops that can be sown on the map you are playing, including modded crops.
- **Jobs:** double-click a job, or select it and choose **Change status**, to switch it between blank, To do and Done.

The default jobs, in order:

1. Plow
2. Lime (pH)
3. Crop Cover
4. Cultivate
5. Plant Crop
6. Fertilize (Nitrogen)
7. Roll
8. Weeding

## Change the lists

Choose **Settings** in the planner.

![The settings window with the job list being reordered](docs/images/settings.png)

- **Jobs:** add, remove, or move jobs up and down.
- **Added crops:** add a crop the mod missed. It shows up in the crop list for every field. This is only a label and does not make the crop plantable on the map.

*The window images above are illustrations, not in-game screenshots. The game's own style will look a little different.*

## Saves and multiplayer

- Plans and settings are stored in `cropPrepPlanner.xml` inside each savegame.
- In multiplayer, every farm has its own plans and settings. The server checks each change and only lets players edit the plans of their own farm.

## Report a problem or suggest a feature

[Open an issue](https://github.com/xavlios/FS25_Crop-Prep-Planner/issues/new/choose) and pick **Bug report** or **Feature request**. For bugs, have the `log.txt` from `Documents/My Games/FarmingSimulator2025` ready.
