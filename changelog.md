# Changelog

Every version of Kova, newest first. For more about the newest one, see [latest.md](latest.md).

## 2.7
- KovaLink: Run a file starts another .link or .lua file of the game; its events join in, and files share everything
- KovaLink: choose names and pictures from the game's other files too
- KovaLink: a Lua node that uses shell, require or dofile says so before you play
- An empty game in Lua starts empty; the player you can move is a template, also in Lua

## 2.6.1
- KovaLink: an empty game starts empty, with no nodes or pictures
- KovaLink: the player you can walk around is now a template, "A player to move", under New game

## 2.6
- KovaLink: 3D, with Tom's GPU: a 3D group (make a 3D thing, draw all 3D things, 3D camera, draw a 3D box, draw a triangle)
- KovaLink: 3D models on the Art page, built a layer at a time, turning on the GPU screen while you build
- KovaLink: 3D things work with the other thing nodes, and touching checks depth
- Games with 3D say gpu = true in kova.cart; Kova won't start them on an Advanced Monitor, and the website shows they need a GPU

## 2.5
- KovaLink: M shows a map of the whole game; click it to go there
- KovaLink: Ctrl+F finds words in nodes
- KovaLink: Set its picture and Set its kind are chosen from a list, and a picture that doesn't exist is a mistake
- KovaLink: renaming a picture also renames it in Set its

## 2.4
- KovaLink: Repeat and Repeat until wait for a Wait in their steps before they go round again, or go on

## 2.3
- KovaLink: When a thing is made, and When a thing is removed
- KovaLink: Flip, to mirror a thing's picture left to right or upside down
- KovaLink: Move the camera, to show another part of a world bigger than the screen

## 2.2
- KovaLink: Lists, a new group: make a list, add, change, remove, find, length, and for each item
- KovaLink: Are they touching? says on which side, up, down, left or right
- KovaLink: things that only share an edge count as touching
- KovaLink: a value from a step only works if every way to it runs that step first

## 2.1
- KovaLink: new Repeat until node, which goes on until a wire sets off its until arrow

## 2.0.1
- KovaLink: right-click a wire to delete it
- KovaLink: white wires can be pulled off too

## 2.0
- KovaLink: make games in Kova Dev without writing code, by linking nodes with wires
- Paint pictures for your game in Kova Dev
- Star Catcher, an example game to look at and change

## 1.9
- Kova Dev: a game can be made into one `.kova` file, to share on the website or with a friend
- Website: takes `.kova` files

## 1.8
- Kova Dev: a version of Kova for making games, installed with `Installer dev`
- Code editor with Lua colours, mistakes shown while typing, undo, find, and hints for Kova's functions
- Play your game with F5, on the monitor and in the computer's window
- Start from an empty game, Snake, Tunnel Runner or any cartridge
- Write your game to a floppy, and check it for warnings

## 1.7
- Kova looks for a newer version when it starts, and asks on the monitor whether to update
- Website: separate pages, and every game has its own
- Website: games with sensitive content are blocked

## 1.6
- Game IDs can be any length
- Snake is now game 1 and Tunnel Runner is game 2

## 1.5
- [Website](https://weaponized-toaster.github.io/Kova/) for finding and sharing games
- Install New Game: type a game's ID to put it on a blank floppy
- Delete Game: makes a cartridge blank again
- Verifier: checks every game and warns about anything that could be malicious
- A cartridge's info and save files can no longer run code

## 1.4
- New game: Tunnel Runner, in 3D
- Animations for inserting and ejecting cartridges, starting games, changing screens and moving through menus
- `Installer.lua`, which installs Kova from GitHub

## 1.3
- Games can use any key and typed text, not just seven buttons
- Games can choose their own pause key
- Snake and the menus show real key names, such as SPACE instead of A
- Fixed: letting go of one key stopped you while another key for the same direction was still held

## 1.2
- Plays on Tom's Peripherals GPU monitors, as well as Advanced Monitors
- Games can use full-colour pixels, pictures and 3D on a GPU screen
- Tom's Peripherals ported to Minecraft 26.3
- Kova Keyboard: a wired modem now fits underneath

## 1.1
- Kova Keyboard mod: a keyboard block that leaves your view of the monitor clear

## 1.0
- First version
- Home screen, settings, pause menu and sound
- Games on floppy disk cartridges, which keep their own saves
- First game: Snake
- Play with a pocket computer, a pressure plate floor mat or the computer's own keyboard
