# Tic-Tac-Toe | x86 Assembly

![Language](https://img.shields.io/badge/Language-x86_Assembly-blue)
![Assembler](https://img.shields.io/badge/Assembler-MASM-orange)
![Library](https://img.shields.io/badge/Library-Irvine32-green)
![Platform](https://img.shields.io/badge/Platform-Windows-lightgrey)

A console-based Tic-Tac-Toe game developed entirely in x86 Assembly Language using MASM and the Irvine32 library.

The project extends traditional Tic-Tac-Toe with a rule-based computer opponent, stack-based undo and redo operations, animated replay, persistent score tracking, and an interactive colored console interface.

![Gameplay](screenshots/multiplayer.png)
## Video Demonstration

Watch the game in action, showcasing interactive gameplay,
winning-line highlighting, score tracking, and animated replay.

[![Watch Demo on LinkedIn](https://img.shields.io/badge/Watch_Gameplay_Demo-LinkedIn-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white)](https://lnkd.in/p/dxy3gpaj)

## Features

- Two-player and human vs computer game modes.
- Interactive 3x3 board with arrow-key navigation.
- Colored player marks and highlighted cell selection.
- Rule-based computer opponent.
- Stack-based undo and redo operations.
- Animated replay of completed rounds.
- Table-driven win and draw detection.
- Persistent score tracking through file handling.
- Real-time move history.
- Exit confirmation dialog.

## Gameplay Screenshots

### Game Modes

| Main Menu | Computer Opponent |
|:---:|:---:|
| ![Menu](screenshots/menu.png) | ![Computer](screenshots/computer.png) |

### Undo and Redo

| Undo Operation | Redo Operation |
|:---:|:---:|
| ![Undo](screenshots/undo.png) | ![Redo](screenshots/redo.png) |

### Round Results

| Winning State | Draw State |
|:---:|:---:|
| ![Winner](screenshots/winner.png) | ![Draw](screenshots/draw.png) |

### Animated Replay

Completed rounds can be reconstructed move by move with a 700 ms delay using the existing undo and redo stacks. Replay does not modify the recorded scores.

![Replay](screenshots/replay.png)

## Technical Implementation

| Component | Implementation |
|---|---|
| Game Board | Nine-byte array |
| Win Detection | Table of eight winning combinations |
| Undo Stack | 27-byte array storing move triples |
| Redo Stack | 27-byte array storing undone moves |
| Computer Opponent | Priority-based decision algorithm |
| Replay | Sequential transfer of moves between stacks |
| Score Management | Persistent text file |
| Interface | Irvine32 console rendering procedures |

### Computer Decision Logic

The computer evaluates moves in the following priority order:

1. Complete its own winning combination.
2. Block the opponent's winning combination.
3. Occupy the center cell.
4. Occupy the first available corner.
5. Occupy the first available cell.

Both the computer opponent and win detection use the same winning-lines table.

### Undo and Redo

Each move is stored as a triple containing its row, column, and player mark.

In multiplayer mode, undo and redo process one move at a time. In computer mode, they process two moves together to return control to the human player.

A new move clears the redo stack.

### Persistent Scores

X wins, O wins, and draws are saved in `tictactoe.txt`. The file is automatically generated after a completed round and loaded when the application starts.

## Controls

| Key | Action |
|---|---|
| Arrow Keys | Navigate the board |
| Enter | Place a mark |
| U | Undo |
| R | Redo |
| V | Replay completed round |
| N | Start a new round |
| Esc | Exit with confirmation |

## Technologies Used

- x86 Assembly Language
- Microsoft Macro Assembler (MASM)
- Irvine32 Library
- Microsoft Visual Studio

## Getting Started

### Requirements

- Windows
- Visual Studio with MASM support
- Configured Irvine32 library
- x86 (Win32) build configuration

### Running the Project

1. Clone or download this repository.
2. Create or open a configured MASM/Irvine32 project in Visual Studio.
3. Add `main.asm` to the project.
4. Select the x86 build configuration.
5. Build and run using Ctrl + F5.

## Project Structure

    Tic-Tac-Toe-x86-Assembly/
    |-- main.asm
    |-- README.md
    |-- .gitignore
    |-- screenshots/

The entire game implementation is contained in a single assembly source file. Visual Studio build files and generated score files are excluded from the repository.

## Learning Outcomes

- Low-level memory management
- Array and stack implementation
- Register manipulation
- Conditional branching and control flow
- Rule-based decision-making
- Console graphics and keyboard input
- Persistent file handling

## Author

**Syed Abid Karim**

BS Artificial Intelligence  
FAST-NUCES, Islamabad
