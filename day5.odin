package aoc26

import "core:math"
import "core:mem"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"
import "core:container/intrusive/list"

OpType :: enum {
    None,
    Push,
    Mul,
    Div,
    Replace,
    Oct,
    Pop,
}

Op :: struct {
    type: OpType,
    num: int,
    from: int,
    to: int,
}

to_digit :: proc(c: u8) -> int {
    if c < '0' || c > '9' {
        return -1
    }
    return int(c - '0')
}

parse_ops :: proc(s: string, allocator := context.allocator) -> []Op {
    ops := make([dynamic]Op, 0, strings.count(s, " "), allocator)

    it := s
    for raw_op_str in strings.split_iterator(&it, " ") {
        op_str, _ := strings.substring(raw_op_str, 1, len(raw_op_str)-1)

        switch op_str {
        case "oct":
            append(&ops, {type=.Oct})
            continue
        case "bksp":
            append(&ops, {type=.Pop})
            continue
        }

        if op_str[0] == '*' {
            assert(len(op_str) == 2)
            digit := to_digit(op_str[1])
            assert(digit != -1)
            append(&ops, {type=.Mul, num=digit})
            continue
        } else if op_str[0] == '/' {
            assert(len(op_str) == 2)
            digit := to_digit(op_str[1])
            assert(digit != -1)
            append(&ops, {type=.Div, num=digit})
            continue
        }

        if len(op_str) == 1 {
            digit := to_digit(op_str[0])
            assert(digit != -1)
            append(&ops, {type=.Push, num=digit})
            continue
        }

        assert(len(op_str) == 4)
        assert(op_str[1] == '-' && op_str[2] == '>')
        from := to_digit(op_str[0])
        to := to_digit(op_str[3])
        append(&ops, {type=.Replace, from=from, to=to})
    }

    return ops[:]
}

op_replace :: proc(num: int, from: int, to: int) -> int {
    diff := to - from

    if num == 0 && from == 0 {
        return to
    }

    num := num
    it := num
    factor := 1
    for it > 0 {
        div, mod := math.divmod(it, 10)
        if mod == from {
            num += diff * factor
        }

        factor *= 10
        it = div
    }

    return num
}

op_oct :: proc(num: int) -> int {
    num := num
    result := 0
    factor := 1
    for num > 0 {
        result += (num & 7) * factor
        factor *= 10
        num /= 8
    }
    return result
}

op_execute :: proc(num: int, op: Op) -> int {
    switch op.type {
    case .None: return num
    case .Push: return num*10 + op.num
    case .Mul: return num * op.num
    case .Div: return num / op.num
    case .Replace: return op_replace(num, op.from, op.to)
    case .Oct: return op_oct(num)
    case .Pop: return num/10
    }
    unreachable()
}

check_all :: proc(unique: ^map[int]struct{}, prev: int, ops: []Op, depth := 0, max_depth := -1, max_num := -1) {
    if max_depth >= 0 && depth >= max_depth {
        return
    }

    /*
       MIND DUMP
       What criteria does a branch need to fulfill in order to be pruned?
       - produces 0
       Wait. If the branch produces an already existing number that means
       another branch has already explored this path and we can stop searching.
     */

    for op in ops {
        next := op_execute(prev, op)
        if (max_depth >= 0 || !(next in unique)) && (max_num < 0 || next < max_num) {
            unique[next] = {}
            check_all(unique, next, ops, depth+1, max_depth, max_num)
        }
    }
}

main :: proc() {
    input := "[bksp] [2] [9] [0->4] [*9] [/2] [oct] [*6] [1->9]"

    ops := parse_ops(input)
    defer delete(ops)

    {
        unique := make(map[int]struct{})
        defer delete(unique)
        unique[0] = {}

        check_all(&unique, 0, ops, max_depth=3)

        result := 0
        for k, _ in unique {
            result += k
        }
        fmt.printfln("Part 1: %v", result)
    }

    {
        unique := make(map[int]struct{})
        defer delete(unique)
        unique[0] = {}

        check_all(&unique, 0, ops, max_num=10000)

        result := 0
        for k, _ in unique {
            result += k
        }
        fmt.printfln("Part 2: %v", result)
    }
}

@(test)
parsing_exaple_part1 :: proc(t: ^testing.T) {
    input := "[9] [*9] [/2] [1->9] [oct] [bksp]"

    expected := [?]Op {
        {type=.Push, num=9},
        {type=.Mul, num=9},
        {type=.Div, num=2},
        {type=.Replace, from=1, to=9},
        {type=.Oct},
        {type=.Pop},
    }

    ops := parse_ops(input)
    defer delete(ops)

    testing.expect_value(t, len(ops), len(expected))
    for op, i in ops {
        testing.expect_value(t, op, expected[i])
    }
}

@(test)
test_perform_op :: proc(t: ^testing.T) {
    testing.expect_value(t, op_execute(1, {type=.Push, num=2}), 12)
    testing.expect_value(t, op_execute(0, {type=.Push, num=3}), 3)
    testing.expect_value(t, op_execute(3, {type=.Push, num=3}), 33)

    testing.expect_value(t, op_execute(3, {type=.Mul, num=2}), 6)
    testing.expect_value(t, op_execute(123, {type=.Mul, num=11}), 1353)
    testing.expect_value(t, op_execute(0, {type=.Mul, num=11}), 0)

    testing.expect_value(t, op_execute(0, {type=.Div, num=1}), 0)
    testing.expect_value(t, op_execute(118, {type=.Div, num=7}), 16)

    testing.expect_value(t, op_execute(101, {type=.Replace, from=1, to=8}), 808)
    testing.expect_value(t, op_execute(0, {type=.Replace, from=0, to=8}), 8)

    testing.expect_value(t, op_execute(0, {type=.Oct}), 0)
    testing.expect_value(t, op_execute(123, {type=.Oct}), 173)
    testing.expect_value(t, op_execute(173, {type=.Oct}), 255)

    testing.expect_value(t, op_execute(0, {type=.Pop}), 0)
    testing.expect_value(t, op_execute(26, {type=.Pop}), 2)
    testing.expect_value(t, op_execute(2, {type=.Pop}), 0)
}

@(test)
day5_example_part1 :: proc(t: ^testing.T) {
    input := "[9] [*9] [/2] [1->9] [oct] [bksp]"

    ops := parse_ops(input)
    defer delete(ops)
    n := len(ops)

    unique := make(map[int]struct{})
    defer delete(unique)
    unique[0] = {}

    check_all(&unique, 0, ops, max_depth=3)

    result := 0
    for k, _ in unique {
        result += k
    }
    testing.expect_value(t, result, 4268)
}

@(test)
day5_example_part2 :: proc(t: ^testing.T) {
    input := "[9] [*9] [/2] [1->9] [oct] [bksp]"

    ops := parse_ops(input)
    defer delete(ops)
    n := len(ops)

    unique := make(map[int]struct{})
    defer delete(unique)
    unique[0] = {}

    check_all(&unique, 0, ops, max_num=10000)

    result := 0
    for k, _ in unique {
        result += k
    }
    testing.expect_value(t, result, 35332647)
}
