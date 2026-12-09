package aoc26

import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"

/*
   FIRST THOUGHTS
   This just screams wave function collapse without the random picking stuff.
   It also feels a little like sudoku, don't know why.
 */

Trace :: enum {
    Obstruction, // #
    Damaged,     // .
    Vertical,    // -
    Horizontal,  // |
    South_East,  // F
    South_West,  // 7
    North_East,  // L
    North_West,  // J
}

Connection :: enum {
    Up,
    Down,
    Left,
    Right,
}

Connection_Set :: bit_set[Connection]

Mainboard :: struct {
    width, height: int,
    traces: []Trace,
}

mainboard_parse :: proc(input: string, allocator := context.allocator) -> Mainboard {
    input := strings.trim_space(input)

    width := strings.index_byte(input, '\n')
    height := strings.count(input, "\n") + 1
    traces := make([]Trace, width*height, allocator)

    it := input
    y := 0
    for line in strings.split_lines_iterator(&it) {
        ensure(len(line) == width)
        for c, x in line {
            trace: Trace

            switch c {
            case '#': trace = .Obstruction
            case '.': trace = .Damaged
            case '|': trace = .Vertical
            case '-': trace = .Horizontal
            case 'F': trace = .South_East
            case '7': trace = .South_West
            case 'L': trace = .North_East
            case 'J': trace = .North_West
            case:
                fmt.panicf("Invalid input character: %v", c)
            }

            traces[x+y*width] = trace
        }
        y += 1
    }

    return {
        width = width,
        height = height,
        traces = traces,
    }
}

mainboard_print :: proc(board: Mainboard) {
    for y in 0..<board.height {
        for x in 0..<board.width {
            switch mainboard_get(board, x, y) {
            case .Obstruction: fmt.print('#')
            case .Damaged:     fmt.print('.')
            case .Vertical:    fmt.print('|')
            case .Horizontal:  fmt.print('-')
            case .South_East:  fmt.print('F')
            case .South_West:  fmt.print('7')
            case .North_East:  fmt.print('L')
            case .North_West:  fmt.print('J')
            }
        }
        fmt.println()
    }
}

mainboard_get :: proc(board: Mainboard, x, y: int) -> Trace {
    if x < 0 || x >= board.width || y < 0 || y >= board.height {
        return .Obstruction
    }
    return board.traces[x+y*board.width]
}

mainboard_possible_connections :: proc(board: Mainboard, x, y: int) -> Connection_Set {
    trace := mainboard_get(board, x, y)
    if trace != .Damaged {
        return {}
    }

    connections: Connection_Set

    up    := mainboard_get(board, x, y-1)
    down  := mainboard_get(board, x, y+1)
    left  := mainboard_get(board, x-1, y)
    right := mainboard_get(board, x+1, y)

    // We HAVE to connect to traces leading into us that are known, so check
    // those first.

    if up == .Vertical || up == .South_East || up == .South_West { connections |= {.Up} }
    if down == .Vertical || down == .North_East || down == .North_West { connections |= {.Down} }
    if left == .Horizontal || left == .North_East || left == .South_East { connections |= {.Left} }
    if right == .Horizontal || right == .North_West || right == .South_West { connections |= {.Right} }

    if card(connections) == 2 {
        return connections
    }

    if up == .Damaged { connections |= {.Up} }
    if down == .Damaged { connections |= {.Down} }
    if left == .Damaged { connections |= {.Left} }
    if right == .Damaged { connections |= {.Right} }

    return connections
}

connections_to_trace :: proc(set: Connection_Set) -> Trace {
    if card(set) != 2 {
        return .Damaged
    }

    switch set {
    case {.Left, .Right}: return .Horizontal
    case {.Up, .Down}: return .Vertical
    case {.Right, .Down}: return .South_East
    case {.Left, .Down}: return .South_West
    case {.Right, .Up}: return .North_East
    case {.Left, .Up}: return .North_West
    }

    return .Obstruction
}

mainboard_collapse :: proc(board: ^Mainboard) {
    for {
        updated := false
        for y in 0..<board.height {
            for x in 0..<board.width {
                trace := mainboard_get(board^, x, y)
                if trace != .Damaged {
                    continue
                }

                connections := mainboard_possible_connections(board^, x, y)
                new_trace := connections_to_trace(connections)
                if new_trace != trace {
                    updated = true
                }

                board.traces[x+y*board.width] = new_trace
            }
        }

        if !updated {
            break
        }
    }
}

mainboard_get_print_time :: proc(board: Mainboard) -> int {
    total := 0
    for y in 0..<board.height {
        for x in 0..<board.width {
            position_factor := 1 + x*1000 + y
            switch mainboard_get(board, x, y) {
            case .Obstruction:
            case .Damaged:
            case .Vertical: total += 2 * position_factor
            case .Horizontal: total += 3 * position_factor
            case .South_East: total += 5 * position_factor
            case .South_West: total += 7 * position_factor
            case .North_East: total += 11 * position_factor
            case .North_West: total += 13 * position_factor
            }
        }
    }
    return total
}

main :: proc() {
    // input_raw, err := os.read_entire_file("day9-input.txt", context.allocator)
    // assert(err == nil)
    // defer delete(input_raw)
    // input := string(input_raw)
    //
    // board := mainboard_parse(input)
    // defer delete(board.traces)
    // mainboard_collapse(&board)
    // fmt.printfln("Part 1: %v", mainboard_get_print_time(board))

    input := """
    ..........
    .|.F..|...
    ..|....-..
    ...L.F-..J
    L...#...-.
    .....-...|
    ..7#L..|..
    |.........
    ..||..-.-.
    ..........
    """
    _ = ""

    board := mainboard_parse(input)
    defer delete(board.traces)
    mainboard_collapse(&board)
    mainboard_print(board)
}

@(test)
day9_example_part1 :: proc(t: ^testing.T) {
    {
        input := """
        ...#..
        ......
        F...F.
        L..7..
        ......
        ...#..
        """
        _ = ""

        board := mainboard_parse(input)
        defer delete(board.traces)
        mainboard_collapse(&board)
        testing.expect_value(t, mainboard_get_print_time(board), 290521)
    }

    {
        input := """
        F-7
        |#|
        L-J
        """
        _ = ""

        board := mainboard_parse(input)
        defer delete(board.traces)
        mainboard_collapse(&board)
        testing.expect_value(t, mainboard_get_print_time(board), 50104)
    }

    {
        input := """
        ..........
        .|.F..|...
        ..|....-..
        ...L.F-..J
        L...#...-.
        .....-...|
        ..7#L..|..
        |.........
        ..||..-.-.
        ..........
        """
        _ = ""

        board := mainboard_parse(input)
        defer delete(board.traces)
        mainboard_collapse(&board)
        testing.expect_value(t, mainboard_get_print_time(board), 1853455)
    }
}
