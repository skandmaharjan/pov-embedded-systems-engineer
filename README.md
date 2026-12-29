# POV: Embedded Systems Engineer

![Cover](screenshots/cover.jpg)

I made this game because I want to be an embedded systems engineer. You sit at a workbench, write code for a small computer chip, and then see that code run something real, like the docking light on a space station or the motors on a drone.

**[Play it on Roblox](https://www.roblox.com/games/108275566316863)**

## How it plays

Each job starts with someone who needs help. You fill in the missing parts of the code, run it on the board, and check the signal on the oscilloscope. If it's wrong, the game shows you what your code really did and why. When it works, you get to see the machine running on it.

| Write the code | Check the signal |
|---|---|
| ![Code screen](screenshots/code.jpg) | ![Oscilloscope](screenshots/oscilloscope.jpg) |
| **Help a space station** | **Stop a robot arm** |
| ![Space station](screenshots/space-station.jpg) | ![Robot arm](screenshots/robot-arm.jpg) |

| Launch a rocket | Keep a drone in the air |
|---|---|
| ![Rocket](screenshots/rocket.jpg) | ![Drone](screenshots/drone.jpg) |

## What it teaches

| Lesson | What you learn |
|---|---|
| 1. Blink | Outputs, loops and timing |
| 2. Buttons | Inputs, pull-ups, and why one press can count as five |
| 3. Power control | PWM and duty cycle |
| 4. Sensors | Reading a light sensor with an ADC, and picking a threshold |
| 5. Serial | UART, baud rate, and reading a letter off the wire bit by bit |
| 6. New boards | Moving the same code to a board with different pins and voltage |

There's also a free lab with 10 programs you can change however you like, and a 27 page handbook for looking things up. Lessons give up to three stars each, and stars move you up from Intern to Chief engineer.

| Lessons | Handbook |
|---|---|
| ![Lessons](screenshots/lessons.jpg) | ![Handbook](screenshots/handbook.jpg) |
| **Three boards** | **Light sensor** |
| ![Boards](screenshots/boards.jpg) | ![Sensor](screenshots/sensor.jpg) |

The boards are made up, so you won't find them in a store. The main one follows the pin names and part placement of a real development board, with its own name and artwork.

## How it works

The part I like most is the pretend chip in [`ChipSim.luau`](src/ReplicatedStorage/Lab/ChipSim.luau). Every program in the game runs on it as a loop that never ends, like `main()` on a real chip. It keeps a history of every pin, and the oscilloscope draws from that history. The buttons even bounce for a few milliseconds like real metal contacts, so the bug in lesson 2 happens for a real reason.

| Folder | What's in it |
|---|---|
| [`src/ReplicatedStorage/Lab`](src/ReplicatedStorage/Lab) | The chip, lessons, oscilloscope, code screen, handbook and intro |
| [`src/StarterPlayer`](src/StarterPlayer) | The script that runs the game for each player |
| [`src/ServerScriptService`](src/ServerScriptService) | Saving stars |
| [`src/ServerStorage/UnitTest`](src/ServerStorage/UnitTest) | Tests for the lessons and ranks |
| [`blender`](blender) | Python scripts that build the 3D models and pictures |

It's written in Luau with Roblox Studio, and the models come from Blender. The scripts here are a copy for reading. The 3D models and the rest of the scene live in the Roblox place, so this won't run on its own.
