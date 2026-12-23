![Crop Prep Planner: pick a field, line up the jobs, choose the crop](docs/images/banner.png)

# Crop Prep Planner

A Farming Simulator 25 mod for planning field work. It adds a page to the game menu where you click a field on the map, mark the jobs it needs, and choose the crop you want to plant there.

It is a checklist: it does not do the field work or send AI workers, and you mark jobs as done yourself.

## Install

1. Download `FS25_CropPrepPlanner.zip` from the [releases page](https://github.com/xavlios/FS25_Crop-Prep-Planner/releases).
2. Put the zip, still zipped, in your mods folder: `Documents/My Games/FarmingSimulator2025/mods`
3. Turn on **Crop Prep Planner** when you start or load a save.

The mod needs game version 1.26 or newer and is available in English and German.

Use the zip attached to the release, not GitHub's "Source code" zip. Keep its file name, because the game only accepts letters, numbers and underscores in mod names.

## Plan a field

Open the game menu and choose the **Crop Prep Planner** tab on the left, right below the map. **Right Ctrl + P** opens it directly, and you can change that key in the game's controls menu.

![In-game screenshot of the planner page: field 3 is selected, with its crop and jobs on the left and the map on the right](docs/images/planner.png)

- **Map:** click a field to select it. Drag to move the map and scroll to zoom. The selected field has a green outline, and fields with jobs left to do have an orange one.
- **Field:** the same choice as a list, and the way to pick a field with a gamepad. Your own fields are listed first, with the number of jobs left to do. The page opens on the field you are standing or driving on.
- **Crop:** the crops that can be sown on the map you are playing, including modded crops.
- **Jobs:** double-click a job, or select it and choose **Change status**, to switch it between blank, To do and Done. **Clear field** resets the jobs and the crop for the selected field.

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

Choose **Settings** at the bottom of the page.

![In-game screenshot of the settings window with the eight default jobs](docs/images/settings.png)

- **Jobs:** add, remove, or move jobs up and down.
- **Added crops:** switch **List to edit** to **Added crops** and choose **Add** to type in a crop the mod missed. It shows up in the crop list for every field. This is only a label and does not make the crop plantable on the map.

![In-game screenshot of the window for typing the name of a crop to add](docs/images/add-crop.png)

## Saves and multiplayer

- Plans and settings are stored in `FS25_CropPrepPlanner/cropPrepPlanner.xml` inside each savegame.
- The mod works on hosted games and dedicated servers. The server needs the mod, and so does everyone who joins, all with the same version.
- Changes show up right away for everyone on the same farm, and players who join later get the current plans.
- Every farm has its own plans and settings. The server checks each change and only lets players edit the plans of their own farm.

## Report a problem or suggest a feature

[Open an issue](https://github.com/xavlios/FS25_Crop-Prep-Planner/issues/new/choose) and pick **Bug report** or **Feature request**. For bugs, have the `log.txt` from `Documents/My Games/FarmingSimulator2025` ready.
