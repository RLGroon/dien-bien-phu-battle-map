# Dien Bien Phu battle map

**This is a small excerpt from a game that is still being made.** It shows one system, the battle map, on one hill. The full game is private.

Designed and directed by Richard Groon, built with AI coding tools.

![The battle map in the middle of a fight](pictures/battle_map.png)

## What the game is

A single-player game about the battle of Dien Bien Phu in 1954. The player leads the French defence of a hill position against Viet Minh attacks, both as a soldier on foot in 3D and as the commander who moves units on a map.

## What this excerpt does

It opens the commander's map of one hill, Eliane 2, while a battle runs underneath it. You get reports from your own men, work out what is probably going on, and decide: where to send a unit, what to spend points on, and whether a mortar strike is worth the danger to your own men.

## The problem it deals with

A map that shows everything leaves nothing to work out. A map that shows only what is visible this second is hard to use. This one shows what your side has seen, how old each report is, and nothing it does not know.

The two pictures here are the same moment. The first is what the player sees. In the second, a test script has drawn every real enemy on top as a white dot. There were 83 enemies on the hill. The map knew about 51 of them, either in sight or seen in the last 21 seconds. The group coming in from the east is mostly missing.

![The same moment with every real enemy drawn as a white dot](pictures/battle_map_with_real_enemies.png)

## The choices, and what they mean for the player

| Choice | What it means in play |
| --- | --- |
| An enemy is on the map only if one of your men can see him. Hills and trench walls block the view. | An empty part of the map may be safe, or may only be unwatched. |
| An enemy who drops out of sight turns gray, stays where he was last seen, shows how long ago that was, and fades away over 20 seconds. | You judge how far to trust an old report. |
| A marker gives the kind of enemy (rifles, submachine guns, machine gun), never the number. | You know what is there, not how much. |
| Trenches are coloured by who holds them as far as your side knows. | "Nobody seen in it" does not mean empty. |
| There is one order, "go here". The unit decides whether that means defend or attack. You can add points along the way, or tell it to stay exactly there. | You decide where and when, not each man's move. |
| Units and strikes cost points. Every death costs a ticket, and a side with no tickets has lost. | Calling more men is not free if they die. |
| A strike takes 25 to 40 seconds to land and can hit your own men. A circle shows the danger zone. | You aim at where the enemy will be, using reports that are getting older. |
| The battle keeps running while you read the map. | Waiting for a better report has a cost. |

## How to run it

You need Godot 4.5, a free game engine. There is nothing else to install.

1. On this page press the green **Code** button, then **Download ZIP**. Open the ZIP file to unpack it.
2. Download Godot 4.5 (the standard version, not the .NET one) from https://godotengine.org/download/archive/4.5-stable/ and open it.
3. Press **Import**, pick the file `project.godot` in the unpacked folder, and confirm.
4. When the project is open, press the play button (a triangle) at the top right.

Your units are placed first. Press **Space** to start the attack.

| Key or mouse | What it does |
| --- | --- |
| Left click on a unit or its card, or 1 to 9 | pick a unit |
| Right click | go there |
| Shift + right click | add another point to the way |
| Alt + right click | stay exactly there |
| Click a box in the bottom row | call a unit or a strike (for a strike, then click the target) |
| Wheel, drag | zoom and move the map |
| L, Tab | legend, close or open the map |
| R | start again, after the end |

The Viet Minh win by holding the summit for 2 minutes. A side with no tickets left has lost.

## What is from the game and what is not

- `map/` is the game's own code: the map, the sightings, the orders and the rules. Only comments and file paths were changed.
- `stand_in/` was written for this excerpt. In the full game the map sits on top of a 3D battle that is far too large to show here. This folder replaces it with a simple battle in which each man is a point that walks, looks and shoots. Its numbers are guesses, set so that the hill can be lost.
- `data/` holds the hill, the prices and the rules, taken from the game. A few numbers were changed to fit the simple battle.
- `tests/` has the checks and the script that makes the two pictures.

## What was tested

`tests/check.tscn` runs 25 checks without a window, and all 25 pass on Godot 4.5 on Linux. In one simulated fight the check looked at the map four times a second and tested 1,820 fresh sightings. Each time the enemy really was in view of the man who reported him. To run it yourself, open that file in Godot and press "Run Current Scene".

It has not been tested on a Mac or on Windows.

## What is unfinished

- The full game is in development and has no finished version.
- In this excerpt men do not take cover on their own, throw grenades or treat the wounded.
- The "forward spawn" on the map belongs to playing on foot, which is not in this excerpt.
- Prices, ranges and hit chances are first guesses and have not been balanced by playing.
- There is one hill, one side to play and no sound.

## Sources

The hill is based on Eliane 2 (hill A1). The trench layout is adapted from a published Vietnamese plan of the battle, drawn at 80 percent of its size, with details added. It is not an exact historical record.

Ground heights are reworked from Copernicus GLO-30: © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

No licence has been chosen for this code yet, so all rights are reserved.
