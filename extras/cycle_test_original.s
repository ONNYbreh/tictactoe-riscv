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

.data
board: .word 0,0,0,0,0,0,0,0,0
win_lines: .word 0,1,2, 3,4,5, 6,7,8, 0,3,6, 1,4,7, 2,5,8, 0,4,8, 2,4,6
instructions: .string "\nTIC-TAC-TOE\nSet switches 0..3 LEFT-TO-RIGHT as binary 0001 to 1001.\nToggle switch 7 ON to submit, then turn switch 7 OFF.\nSwitches 4..6 are unused.\n"
prompt_x: .string "\nPlayer X, enter position (1-9): "
prompt_o: .string "\nPlayer O, enter position (1-9): "
bad_range: .string "Invalid input. Set the switches to a value from 1 to 9.\n"
occupied_msg: .string "That cell is occupied. Choose another position.\n"
win_x_msg: .string "\nPlayer X wins!\n"
win_o_msg: .string "\nPlayer O wins!\n"
draw_msg: .string "\nDraw! The board is full.\n"
row_line: .string "\n--+---+--\n"
end_line: .string "\n"
separator: .string " | "
top_line: .string "\n"

.text
.globl main
main:
    la s2, board
    li s0, 1
    li s1, 0

    la a0, instructions
    li a7, 4
    ecall

game_loop:
    jal ra, display_board

prompt_current:
    li t0, 1
    beq s0, t0, prompt_x_turn
    la a0, prompt_o
    li a7, 4
    ecall
    j get_input

prompt_x_turn:
    la a0, prompt_x
    li a7, 4
    ecall

get_input:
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
    jal ra, read_switches
    beq a0, x0, invalid_range
    li t0, 10
    bge a0, t0, invalid_range

    addi t0, a0, -1
    slli t0, t0, 2
    add t0, s2, t0
    lw t1, 0(t0)
    bne t1, x0, occupied_cell

    sw s0, 0(t0)
    addi s1, s1, 1

    jal ra, check_win
    bne a0, x0, player_won

    li t0, 9
    beq s1, t0, game_draw

    xori s0, s0, 3
    j game_loop

invalid_range:
    la a0, bad_range
    li a7, 4
    ecall
    j prompt_current

occupied_cell:
    la a0, occupied_msg
    li a7, 4
    ecall
    j prompt_current

player_won:
    jal ra, display_board
    li t0, 1
    beq s0, t0, player_x_won
    la a0, win_o_msg
    li a7, 4
    ecall
    j stop_program

player_x_won:
    la a0, win_x_msg
    li a7, 4
    ecall
    j stop_program

game_draw:
    jal ra, display_board
    la a0, draw_msg
    li a7, 4
    ecall

stop_program:
    li a7, 10
    ecall

# Switches 0..3 are interpreted LEFT-TO-RIGHT as a normal binary number.
# Switch 7 is the submit switch; wait for it to turn OFF before returning.
read_switches:
    li t0, 0xf0000000
wait_for_submit:
    lw t1, 0(t0)
    andi t2, t1, 128
    beq t2, x0, wait_for_submit
    andi a0, t1, 15
    # Reverse the 4 input bits so switch 0 is the leftmost/MSB.
    li t3, 0
    andi t2, a0, 1
    slli t2, t2, 3
    or t3, t3, t2
    srli t2, a0, 1
    andi t2, t2, 1
    slli t2, t2, 2
    or t3, t3, t2
    srli t2, a0, 2
    andi t2, t2, 1
    slli t2, t2, 1
    or t3, t3, t2
    srli t2, a0, 3
    andi t2, t2, 1
    or t3, t3, t2
    mv a0, t3
    # BENCHMARK: remember an input was read; in benchmark mode don't wait for switch 7 OFF
    li s10, 1
    andi t2, t1, 64
    bne t2, x0, bench_release_done
wait_for_submit_release:
    lw t1, 0(t0)
    andi t2, t1, 128
    bne t2, x0, wait_for_submit_release
bench_release_done:
    ret

# Print the board; 0 = empty, 1 = X, 2 = O.
display_board:
    la a0, top_line
    li a7, 4
    ecall

    la t0, board
    li t1, 0

print_cell:
    lw t2, 0(t0)
    beq t2, x0, print_position
    li t3, 1
    beq t2, t3, print_x
    li a0, 79
    li a7, 11
    ecall
    j after_cell

print_x:
    li a0, 88
    li a7, 11
    ecall
    j after_cell

print_position:
    addi a0, t1, 49
    li a7, 11
    ecall

after_cell:
    addi t1, t1, 1
    addi t0, t0, 4
    li t4, 9
    beq t1, t4, board_done
    li t4, 3
    beq t1, t4, print_row_line
    li t4, 6
    beq t1, t4, print_row_line
    la a0, separator
    li a7, 4
    ecall
    j print_cell

print_row_line:
    la a0, row_line
    li a7, 4
    ecall
    j print_cell

board_done:
    la a0, end_line
    li a7, 4
    ecall
    ret
# Return a0 = 1 if any win line is complete, otherwise a0 = 0.
check_win:
    la t0, win_lines
    li t1, 8
check_line:
    lw t2, 0(t0)
    slli t2, t2, 2
    add t2, s2, t2
    lw t3, 0(t2)
    beq t3, x0, next_line

    lw t2, 4(t0)
    slli t2, t2, 2
    add t2, s2, t2
    lw t4, 0(t2)
    bne t3, t4, next_line

    lw t2, 8(t0)
    slli t2, t2, 2
    add t2, s2, t2
    lw t4, 0(t2)
    bne t3, t4, next_line

    li a0, 1
    ret

next_line:
    addi t0, t0, 12
    addi t1, t1, -1
    bne t1, x0, check_line
    li a0, 0
    ret
