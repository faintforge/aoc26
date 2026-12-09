package aoc26

import "core:slice"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"

/*
   FIRST THOUGHTS
   This just screams wave function collapse without the random picking stuff.
   It also feels a little like sudoku, don't know why.

   PART 2
   It it time for a backtracking solver? This feels a lot like a sudoku.

   Rules:
   - One *single* closed loop
   - Trace must have strictly 2 followable connections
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


Connection_Set :: struct {
    set: bit_set[Connection],
    is_trace: bit_set[Connection],
}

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
    // #partial switch trace {
    // case .Obstruction: return {}
    // case .Vertical: return {.Up, .Down}
    // case .Horizontal: return {.Left, .Right}
    // case .South_East: return {.Right, .Down}
    // case .South_West: return {.Left, .Right}
    // case .North_East: return {.Right, .Up}
    // case .North_West: return {.Left, .Up}
    // }

    connections: Connection_Set

    up    := mainboard_get(board, x, y-1)
    down  := mainboard_get(board, x, y+1)
    left  := mainboard_get(board, x-1, y)
    right := mainboard_get(board, x+1, y)

    // We HAVE to connect to traces leading into us that are known, so check
    // those first.

    if up == .Vertical || up == .South_East || up == .South_West {
        connections.set += {.Up}
        connections.is_trace += {.Up}
    }
    if down == .Vertical || down == .North_East || down == .North_West {
        connections.set += {.Down}
        connections.is_trace += {.Down}
    }
    if left == .Horizontal || left == .North_East || left == .South_East {
        connections.set += {.Left}
        connections.is_trace += {.Left}
    }
    if right == .Horizontal || right == .North_West || right == .South_West {
        connections.set += {.Right}
        connections.is_trace += {.Right}
    }

    if card(connections.set) == 2 {
        return connections
    }

    if up == .Damaged {
        connections.set += {.Up}
        connections.is_trace -= {.Up}
    }
    if down == .Damaged {
        connections.set += {.Down}
        connections.is_trace -= {.Down}
    }
    if left == .Damaged {
        connections.set += {.Left}
        connections.is_trace -= {.Left}
    }
    if right == .Damaged {
        connections.set += {.Right}
        connections.is_trace -= {.Right}
    }

    return connections
}

connections_to_trace :: proc(set: Connection_Set) -> Trace {
    if card(set.set) != 2 {
        return .Damaged
    }

    switch set.set {
    case {.Left, .Right}: return .Horizontal
    case {.Up, .Down}:    return .Vertical
    case {.Right, .Down}: return .South_East
    case {.Left, .Down}:  return .South_West
    case {.Right, .Up}:   return .North_East
    case {.Left, .Up}:    return .North_West
    }

    return .Obstruction
}

connections_to_traces :: proc(set: Connection_Set) -> bit_set[Trace] {
    traces: bit_set[Trace]
    has_trace_connection := card(set.is_trace) > 0

    if card(set.is_trace) == 2 {
        traces += {connections_to_trace(set)}
        return traces
    }

    for conn in set.is_trace {
        if (bit_set[Connection]{.Left, .Right} & set.is_trace != {}) && set.set >= {.Left, .Right} { traces += {.Horizontal} }
        if (bit_set[Connection]{.Up, .Down} & set.is_trace != {}) && set.set >= {.Up, .Down} { traces += {.Vertical} }
        if (bit_set[Connection]{.Right, .Down} & set.is_trace != {}) && set.set >= {.Right, .Down} { traces += {.South_East} }
        if (bit_set[Connection]{.Left, .Down} & set.is_trace != {}) && set.set >= {.Left, .Down} { traces += {.South_West} }
        if (bit_set[Connection]{.Right, .Up} & set.is_trace != {}) && set.set >= {.Right, .Up} { traces += {.North_East} }
        if (bit_set[Connection]{.Left, .Up} & set.is_trace != {}) && set.set >= {.Left, .Up} { traces += {.North_West} }
    }

    return traces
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

mainboard_valid_trace :: proc(board: Mainboard, x, y: int) -> (valid: bool, trace: Trace) {
    trace = mainboard_get(board, x, y)
    connections := mainboard_possible_connections(board, x, y)
    switch trace {
    case .Obstruction: return true, trace
    case .Damaged: return false, trace
    case .Vertical: return connections.set >= {.Up, .Down}, trace
    case .Horizontal: return connections.set >= {.Left, .Right}, trace
    case .South_East: return connections.set >= {.Down, .Right}, trace
    case .South_West: return connections.set >= {.Down, .Left}, trace
    case .North_East: return connections.set >= {.Up, .Right}, trace
    case .North_West: return connections.set >= {.Up, .Left}, trace
    }
    return false, trace
}

mainboard_valid :: proc(board: Mainboard) -> (valid: bool, x, y: int) {
    for y in 0..<board.height {
        for x in 0..<board.width {
            valid, _ := mainboard_valid_trace(board, x, y)
            if !valid {
                return false, x, y
            }
        }
    }
    return true, -1, -1
}

mainboard_first_damaged :: proc(board: Mainboard, start_x, start_y: int) -> (x, y: int) {
    for y in start_y..<board.height {
        for x in 0..<board.width {
            if board.traces[x+y*board.width] == .Damaged {
                return x, y
            }
        }
    }
    return -1, -1
}

mainboard_valid_partial :: proc(board: Mainboard, end_x, end_y: int) -> bool {
    ensure(end_x < board.width && end_y < board.height)
    for y in 0..=end_y {
        for x in 0..=end_x {
            valid, _ := mainboard_valid_trace(board, x, y)
            if !valid {
                return false
            }
        }
    }
    return true
}

mainboard_solve :: proc(board: ^Mainboard) {
    // https://en.wikipedia.org/wiki/Backtracking
    // https://en.wikipedia.org/wiki/Sudoku_solving_algorithms#Backtracking

    /*
       NEW IDEA
       Don't go left to right, top to bottom. This yields multiple closed loops
       which still satisfies the "strictly 2 connections" constraint.

       Instead, start at top left and follow it until finding a damaged trace
       which we then try to fix, and repeat that while keeping track of what
       traces we've already visited so a "valid" trace can't create a loop too
       small. Only when the next trace after that is the top left we can place
       a trace causing a loop.
     */

    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    valid_traces :: bit_set[Trace]{
        // .Obstruction,
        // .Damaged,
        .Vertical,
        .Horizontal,
        .South_East,
        .South_West,
        .North_East,
        .North_West,
    }

    Stack_Value :: struct #all_or_none { x, y: int, }
    stack := make([dynamic]Stack_Value, context.temp_allocator)

    valid, start_x, start_y := mainboard_valid(board^)
    x, y := start_x, start_y
    for i := 0;; i += 1 {
        trace_ptr := &board.traces[x+y*board.width]

        trace_ptr^ = cast(Trace) (int(trace_ptr^)+1)

        // fmt.println("Attempt", i)

        if int(trace_ptr^) >= len(Trace) {
            if x == start_x && y == start_y {
                panic("All boards searched, none found")
            }

            trace_ptr^ = .Damaged
            prev, ok := pop_safe(&stack)
            if !ok {
                valid, _, _ := mainboard_valid(board^)
                if valid {
                    fmt.println("We have a valid board!!")
                    return
                }

                mainboard_print(board^)
                panic("No valid solution found")
            }
            // fmt.println("Backtrack to", prev.x, prev.y, "from", x, y)
            x, y = prev.x, prev.y

            continue
        }

        valid := mainboard_valid_partial(board^, x, y)
        if valid {
            append(&stack, {x, y})
            next_x, next_y := mainboard_first_damaged(board^, x, y)
            fmt.println("From", x, y, "to", next_x, next_y)
            if next_x <= x && next_y <= y {
                valid, _, _ = mainboard_valid(board^)
                if valid {
                    mainboard_print(board^)
                    panic("This one is valid!")
                }

                mainboard_print(board^)
                panic("The next one shouldn't be behind us!")
            }
            x, y = next_x, next_y
        }
    }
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

    // input := """
    // ..........
    // .|.F..|...
    // ..|....-..
    // ...L.F-..J
    // L...#...-.
    // .....-...|
    // ..7#L..|..
    // |.........
    // ..||..-.-.
    // ..........
    // """
    // _ = ""

    input := """
    F-7#F7
    L.....
    F..JF.
    L..7..
    F.....
    L-J#LJ
    """
    _ = ""

    board := mainboard_parse(input)
    defer delete(board.traces)

    mainboard_collapse(&board)

    fmt.println("Collapsed")
    mainboard_print(board)

    // connections := mainboard_possible_connections(board, 1, 1)
    // traces := connections_to_traces(connections)

    mainboard_solve(&board)
    fmt.println()
    fmt.println("Solved")
    mainboard_print(board)

    // fmt.printfln("Part 2: %v", mainboard_get_print_time(board))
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
