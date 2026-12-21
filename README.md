# Tic-Tac-Toe in RISC-V Assembly

A two-player Tic-Tac-Toe game in RV32I assembly for the [Ripes](https://github.com/mortbopet/Ripes) simulator. It is optimized to run faster and use less memory than the original version.

## Start here

**To play the game, use [`PLAY_THIS_tictactoe.s`](PLAY_THIS_tictactoe.s).** It is the only file you need.

1. Open `PLAY_THIS_tictactoe.s` in Ripes.
2. In the I/O tab, add the **Switches** peripheral with 8 switches (base address `0xf0000000`).
3. Run the program.
4. Set switches 0 to 3, read left to right, to a position from 1 to 9 in binary. For example, `0101` is position 5.
5. Turn switch 7 on to submit, then off again.

```
1 | 2 | 3
--+---+--
4 | 5 | 6
--+---+--
7 | 8 | 9
```

## Results

Measured on the single-cycle processor, where CPI is 1. The valid input is position 5 and the invalid input is `0000`.

| Clock cycles | Original | Optimized | Reduction | Speedup |
| --- | --- | --- | --- | --- |
| Stage 1: start to first prompt | 187 | 30 | 84.0% | 6.23x |
| Stage 1 + one valid input | 477 | 69 | 85.5% | 6.91x |
| **One valid input** | **290** | **39** | **86.6%** | **7.44x** |
| Stage 1 + one invalid input | 230 | 54 | 76.5% | 4.26x |
| **One invalid input** | **43** | **24** | **44.2%** | **1.79x** |

Program size, without the cycle-measuring code:

| Size | Original | Optimized | Reduction |
| --- | --- | --- | --- |
| Code | 648 B (162 instructions) | 400 B (100 instructions) | 38.3% |
| Data | 537 B | 450 B | 16.2% |
| Total | 1185 B | 850 B | 28.3% |

## What was optimized

| Technique | Change |
| --- | --- |
| Bitboards | Each player's pieces are a 9-bit number in a register, instead of an array in memory |
| Loop unrolling | The 8 winning lines are checked one after another with register instructions, with no loop or table |
| Lookup table | One table decodes the switches and rejects invalid input, replacing the bit reversal and range checks |
| Ready-made board text | A move changes one character, and the board prints with one system call |
| Procedure inlining | The game loop has no function calls |
| Shared messages | One prompt and one win message, with the player's letter filled in |
| Skipped work | There is no win check during the first 4 moves, since nobody can have won yet |

## How the optimized game works

```mermaid
flowchart TD
    A([Start]) --> B[Print instructions and set registers]
    B --> C[Print board]
    C --> D[Print prompt]
    D --> E[Wait for switch 7 on, read switches 0 to 3, wait for switch 7 off]
    E --> F{Valid position?}
    F -- No --> G[Print invalid input] --> D
    F -- Yes --> H{Cell occupied?}
    H -- Yes --> I[Print cell occupied] --> D
    H -- No --> J[Place the move]
    J --> K{5 or more moves made?}
    K -- No --> P[Switch player] --> C
    K -- Yes --> L{Winning line?}
    L -- Yes --> M[Print board and winner] --> Z([Exit])
    L -- No --> N{Moves left?}
    N -- Yes --> P
    N -- No --> O[Print board and draw] --> Z
```

## Extras

You don't need these to play. They are in the [`extras`](extras) folder:

| File | What it is |
| --- | --- |
| `original_game.s` | The game before it was optimized |
| `cycle_test_optimized.s` | Optimized game, only for measuring clock cycles |
| `cycle_test_original.s` | Original game, only for measuring clock cycles |
| `TicTacToe_Report.pdf` | Full project report |

The report calls the optimized game `tictactoe_optimized.s`. That is the same game as `PLAY_THIS_tictactoe.s`.

### How to measure clock cycles

A normal run keeps counting cycles while it waits for the player. The two `cycle_test` files use switch 6 to end the program at a fixed point instead.

Select the single-cycle processor, open a `cycle_test` file and set the switches **before** pressing Run:

| Measurement | Switch 6 | Switch 7 | Switches 0 to 3 |
| --- | --- | --- | --- |
| Stage 1: start to first prompt | On | Off | Any |
| Stage 1 + one input | On | On | The position to test |

The program stops by itself. Read the cycle count in Ripes, then:

**Cycles for one input = (Stage 1 + one input) - Stage 1**

## Credits

Course project for Computer Organization and Design (UE24EC352A) at PES University, Bengaluru. The baseline program was generated with ChatGPT. The optimizations were developed with the assistance of Claude (Anthropic).
