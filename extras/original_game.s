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
    jal x1, display_board

prompt_current:
    li t0, 1
    beq s0, t0, prompt_x_turn
    la a0, prompt_o
    li a7, 4
    ecall
    jal x0, get_input

prompt_x_turn:
    la a0, prompt_x
    li a7, 4
    ecall

get_input:
    jal x1, read_switches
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

    jal x1, check_win
    bne a0, x0, player_won

    li t0, 9
    beq s1, t0, game_draw

    xori s0, s0, 3
    jal x0, game_loop

invalid_range:
    la a0, bad_range
    li a7, 4
    ecall
    jal x0, prompt_current

occupied_cell:
    la a0, occupied_msg
    li a7, 4
    ecall
    jal x0, prompt_current

player_won:
    jal x1, display_board
    li t0, 1
    beq s0, t0, player_x_won
    la a0, win_o_msg
    li a7, 4
    ecall
    jal x0, stop_program

player_x_won:
    la a0, win_x_msg
    li a7, 4
    ecall
    jal x0, stop_program

game_draw:
    jal x1, display_board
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
    addi a0, t3, 0
wait_for_submit_release:
    lw t1, 0(t0)
    andi t2, t1, 128
    bne t2, x0, wait_for_submit_release
    jalr x0, x1, 0           # return (same as jalr x0, 0(x1))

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
    jal x0, after_cell

print_x:
    li a0, 88
    li a7, 11
    ecall
    jal x0, after_cell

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
    jal x0, print_cell

print_row_line:
    la a0, row_line
    li a7, 4
    ecall
    jal x0, print_cell

board_done:
    la a0, end_line
    li a7, 4
    ecall
    jalr x0, x1, 0           # return (same as jalr x0, 0(x1))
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
    jalr x0, x1, 0           # return (same as jalr x0, 0(x1))

next_line:
    addi t0, t0, 12
    addi t1, t1, -1
    bne t1, x0, check_line
    li a0, 0
    jalr x0, x1, 0           # return (same as jalr x0, 0(x1))
