# ==========================================================================
# BENCHMARK STOPPER - uses SWITCH 6 (unused by the game)
#   Switch 6 OFF : normal game, nothing changes.
#   Stage 1 (cycles to reach the first prompt):
#       Before pressing Run: switch 6 ON, switch 7 OFF.
#       The program stops right after "Player X, enter position (1-9):".
#   Stage 2 (cycles to take one input and display it):
#       Before pressing Run: switch 6 ON, switch 7 ON, switches 0..3 = a position
#       (e.g. 1000 = position 1). The program reads the input, places it, prints
#       the board and the next prompt, then stops.
#       Cost of one input = Stage 2 cycles - Stage 1 cycles.
#   The stopper code is identical in the original and optimized versions.
# ==========================================================================

# ==========================================================================
# TIC-TAC-TOE for Ripes (RV32I) - OPTIMIZED VERSION
#
# What changed compared with the original (see report for numbers):
#  1. BITBOARDS: each player's pieces are a 9-bit number kept in a register
#     (bit i = cell i). No board array in memory and no memory loads when
#     checking for a win.
#  2. WIN CHECK WITHOUT A TABLE: each of the 8 winning lines is a 9-bit
#     constant. A line is complete when (pieces AND line) == line, which
#     takes 3 instructions per line. The 96-byte win_lines table is gone,
#     and only the player who just moved is checked.
#  3. NO WIN CHECK FOR THE FIRST 4 MOVES: nobody can have 3 in a row yet.
#  4. ONE LOOKUP TABLE FOR THE SWITCHES: the raw switch value (0-15) selects
#     a table entry holding the cell's bit mask (low 16 bits) and its
#     position in the board string (high 16 bits). This replaces the
#     16-instruction bit reversal AND the two range checks; an entry of 0
#     means "invalid input".
#  5. BOARD STRING UPDATED IN PLACE: the board text is stored ready-made and
#     a move overwrites one character ('X' or 'O') in it. Printing the board
#     takes 1 ecall instead of 19 ecalls and a loop of about 150 instructions.
#  6. SHARED MESSAGES: one prompt and one win message; the player letter is
#     patched in with a single sb. prompt_o and win_o_msg are gone.
#  7. NO FUNCTION CALLS IN THE GAME LOOP: switch reading is inlined and all
#     state stays in registers, so there are no jal/ret overheads.
# ==========================================================================

.data
# Indexed by the raw switch bits 0..3 (0-15).
# Entry = (offset of the cell in board_str << 16) | (bit mask of the cell)
# 0 = invalid input (0, 10-15).
move_tab: .word 0x00000000, 0x002d0080, 0x00150008, 0x00000000
          .word 0x00050002, 0x00000000, 0x001d0020, 0x00000000
          .word 0x00010001, 0x00310100, 0x00190010, 0x00000000
          .word 0x00090004, 0x00000000, 0x00290040, 0x00000000

board_str:    .string "\n1 | 2 | 3\n--+---+--\n4 | 5 | 6\n--+---+--\n7 | 8 | 9\n"
instructions: .string "\nTIC-TAC-TOE\nSet switches 0..3 LEFT-TO-RIGHT as binary 0001 to 1001.\nToggle switch 7 ON to submit, then turn switch 7 OFF.\nSwitches 4..6 are unused.\n"
prompt:       .string "\nPlayer X, enter position (1-9): "
win_msg:      .string "\nPlayer X wins!\n"
bad_range:    .string "Invalid input. Set the switches to a value from 1 to 9.\n"
occupied_msg: .string "That cell is occupied. Choose another position.\n"
draw_msg:     .string "\nDraw! The board is full.\n"

# Register use (fixed for the whole program)
#  s0 = moves left (9 -> 0)        s1 = switch address 0xf0000000
#  s3 = current player's bitboard  s4 = other player's bitboard
#  s5 = current player's letter    s6 = &board_str
#  s7 = &prompt                    s8 = &move_tab

.text
.globl main
main:
    la   a0, instructions
    li   a7, 4
    ecall

    li   s0, 9
    li   s1, 0xf0000000
    li   s3, 0
    li   s4, 0
    li   s5, 88              # 'X'
    la   s6, board_str
    la   s7, prompt
    la   s8, move_tab

new_turn:
    mv   a0, s6              # print the whole board with ONE ecall
    li   a7, 4
    ecall

ask:
    mv   a0, s7
    li   a7, 4
    ecall

    # ---------- BENCHMARK STOPPER (same code in both versions) ----------
    # Switch 6 ON = benchmark mode. Stop here (exit) if:
    #   - an input has already been processed (end of stage 2), or
    #   - switch 7 is OFF (end of stage 1: we just reached the prompt)
    li   t0, 0xf0000000
    lw   t1, 0(t0)
    andi t2, t1, 64
    beq  t2, x0, bench_continue
    bne  s10, x0, bench_stop
    andi t2, t1, 128
    bne  t2, x0, bench_continue
bench_stop:
    li   a7, 10
    ecall
bench_continue:
    # --------------------------------------------------------------------
    # ---- read switches (inlined) ----
wait_on:
    lw   t1, 0(s1)
    andi t2, t1, 128
    beq  t2, x0, wait_on
    # BENCHMARK: remember an input was read; in benchmark mode don't wait for switch 7 OFF
    li   s10, 1
    andi t2, t1, 64
    andi t1, t1, 15          # raw switch bits 0..3
    bne  t2, x0, bench_release_done
wait_off:
    lw   t2, 0(s1)
    andi t2, t2, 128
    bne  t2, x0, wait_off
bench_release_done:

    # ---- decode with lookup table (replaces bit reversal + range check) ----
    slli t1, t1, 2
    add  t1, t1, s8
    lw   t1, 0(t1)
    beq  t1, x0, invalid

    andi t2, t1, 0x1FF       # t2 = bit mask of the chosen cell
    or   t3, s3, s4          # all occupied cells
    and  t3, t3, t2
    bne  t3, x0, occupied

    or   s3, s3, t2          # place the piece
    srli t1, t1, 16          # offset of the cell's digit in board_str
    add  t1, t1, s6
    sb   s5, 0(t1)           # replace the digit with 'X' or 'O'

    addi s0, s0, -1
    slti t0, s0, 5           # fewer than 5 moves made -> no win possible
    beq  t0, x0, next_player

    # ---- win check: 8 lines, 3 instructions each, no memory access ----
    andi t0, s3, 0x007       # row 1-2-3
    addi t0, t0, -0x007
    beq  t0, x0, player_won
    andi t0, s3, 0x038       # row 4-5-6
    addi t0, t0, -0x038
    beq  t0, x0, player_won
    andi t0, s3, 0x1C0       # row 7-8-9
    addi t0, t0, -0x1C0
    beq  t0, x0, player_won
    andi t0, s3, 0x049       # column 1-4-7
    addi t0, t0, -0x049
    beq  t0, x0, player_won
    andi t0, s3, 0x092       # column 2-5-8
    addi t0, t0, -0x092
    beq  t0, x0, player_won
    andi t0, s3, 0x124       # column 3-6-9
    addi t0, t0, -0x124
    beq  t0, x0, player_won
    andi t0, s3, 0x111       # diagonal 1-5-9
    addi t0, t0, -0x111
    beq  t0, x0, player_won
    andi t0, s3, 0x054       # diagonal 3-5-7
    addi t0, t0, -0x054
    beq  t0, x0, player_won

    beq  s0, x0, game_draw

next_player:
    mv   t0, s3              # swap the two bitboards
    mv   s3, s4
    mv   s4, t0
    xori s5, s5, 0x17        # 'X' (0x58) <-> 'O' (0x4F)
    sb   s5, 8(s7)           # put the new letter into the prompt
    j    new_turn

invalid:
    la   a0, bad_range
    li   a7, 4
    ecall
    j    ask

occupied:
    la   a0, occupied_msg
    li   a7, 4
    ecall
    j    ask

player_won:
    mv   a0, s6
    li   a7, 4
    ecall
    la   a0, win_msg
    sb   s5, 8(a0)           # put the winner's letter into the message
    ecall                    # a7 is still 4
    j    stop_program

game_draw:
    mv   a0, s6
    li   a7, 4
    ecall
    la   a0, draw_msg
    ecall

stop_program:
    li   a7, 10
    ecall
