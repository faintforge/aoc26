package aoc26

import "base:runtime"
import "core:debug/trace"
import "core:fmt"
import "core:log"
import "core:os"
import "core:slice"
import "core:strings"
import "core:testing"
import "core:time"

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

Trace :: enum u8 {
    Obstruction, // #
    Damaged,     // .
    Vertical,    // -
    Horizontal,  // |
    South_East,  // F
    South_West,  // 7
    North_East,  // L
    North_West,  // J
}

Connection :: enum u8 {
    Up,
    Down,
    Left,
    Right,
}

Connection_Set :: struct {
    set: bit_set[Connection],
    is_trace: bit_set[Connection],
}

Mainboard :: struct #all_or_none {
    width, height: int,
    traces: []Trace,
    connections: []Connection_Set
}

mainboard_parse :: proc(input: string, allocator := context.allocator) -> Mainboard {
    trim_input := strings.trim_space(input)

    width := strings.index_byte(trim_input, '\n')
    if width == -1 { width = len(trim_input) }
    height := strings.count(trim_input, "\n") + 1

    board := Mainboard {
        width = width,
        height = height,
        traces = make([]Trace, width*height, allocator),
        connections = make([]Connection_Set, width*height, allocator),
    }

    it := trim_input
    y := 0
    for line in strings.split_lines_iterator(&it) {
        ensure(len(line) == board.width)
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

            mainboard_set(&board, trace, x, y)
        }
        y += 1
    }

    return board
}

mainboard_print :: proc(board: Mainboard) {
    for y in 0..<board.height {
        for x in 0..<board.width {
            trace, _ := mainboard_get(board, x, y)
            switch trace {
            case .Obstruction: fmt.print('▇')
            case .Damaged:     fmt.print('·')
            case .Vertical:    fmt.print('│')
            case .Horizontal:  fmt.print('─')
            case .South_East:  fmt.print('┌')
            case .South_West:  fmt.print('┐')
            case .North_East:  fmt.print('└')
            case .North_West:  fmt.print('┘')
            }
        }
        fmt.println()
    }
}

mainboard_set :: proc(board: ^Mainboard, trace: Trace, x, y: int) {
    if x < 0 || x >= board.width || y < 0 || y >= board.height {
        return
    }

    add_connection :: proc(board: ^Mainboard, x, y: int, dir: Connection, is_trace: bool) {
        if x < 0 || x >= board.width || y < 0 || y >= board.height {
            return
        }
        set := &board.connections[x+y*board.width]
        set.set += {dir}
        if is_trace {
            set.is_trace += {dir}
        } else {
            set.is_trace -= {dir}
        }
    }

    remove_connection :: proc(board: ^Mainboard, x, y: int, dir: Connection) {
        if x < 0 || x >= board.width || y < 0 || y >= board.height {
            return
        }
        set := &board.connections[x+y*board.width]
        set.set -= {dir}
        set.is_trace -= {dir}
    }

    idx := x+y*board.width
    board.traces[idx] = trace

    switch trace {
    case .Obstruction:
        remove_connection(board, x, y+1, .Up)
        remove_connection(board, x, y-1, .Down)
        remove_connection(board, x+1, y, .Left)
        remove_connection(board, x-1, y, .Right)
    case .Damaged:
        add_connection(board, x, y+1, .Up, false)
        add_connection(board, x, y-1, .Down, false)
        add_connection(board, x+1, y, .Left, false)
        add_connection(board, x-1, y, .Right, false)
    case .Vertical:
        add_connection(board, x, y+1, .Up, true)
        add_connection(board, x, y-1, .Down, true)
        remove_connection(board, x+1, y, .Left)
        remove_connection(board, x-1, y, .Right)
    case .Horizontal:
        remove_connection(board, x, y+1, .Up)
        remove_connection(board, x, y-1, .Down)
        add_connection(board, x+1, y, .Left, true)
        add_connection(board, x-1, y, .Right, true)
    case .South_East:
        add_connection(board, x, y+1, .Up, true)
        remove_connection(board, x, y-1, .Down)
        add_connection(board, x+1, y, .Left, true)
        remove_connection(board, x-1, y, .Right)
    case .South_West:
        add_connection(board, x, y+1, .Up, true)
        remove_connection(board, x, y-1, .Down)
        remove_connection(board, x+1, y, .Left)
        add_connection(board, x-1, y, .Right, true)
    case .North_East:
        remove_connection(board, x, y+1, .Up)
        add_connection(board, x, y-1, .Down, true)
        add_connection(board, x+1, y, .Left, true)
        remove_connection(board, x-1, y, .Right)
    case .North_West:
        remove_connection(board, x, y+1, .Up)
        add_connection(board, x, y-1, .Down, true)
        remove_connection(board, x+1, y, .Left)
        add_connection(board, x-1, y, .Right, true)
    case: unreachable()
    }
}

mainboard_get :: proc(board: Mainboard, x, y: int) -> (trace: Trace, connections: Connection_Set) {
    if x < 0 || x >= board.width || y < 0 || y >= board.height {
        return .Obstruction, {}
    }
    idx := x+y*board.width
    return board.traces[idx], board.connections[idx]
}

connections_to_trace :: proc(set: Connection_Set) -> Trace {
    if card(set.set) != 2 && card(set.is_trace) != 2 {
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

    switch set.is_trace {
    case {.Left, .Right}: return .Horizontal
    case {.Up, .Down}:    return .Vertical
    case {.Right, .Down}: return .South_East
    case {.Left, .Down}:  return .South_West
    case {.Right, .Up}:   return .North_East
    case {.Left, .Up}:    return .North_West
    }

    return .Obstruction
}

mainboard_collapse :: proc(board: ^Mainboard) {
    for {
        updated := false
        for y in 0..<board.height {
            for x in 0..<board.width {
                trace, connections := mainboard_get(board^, x, y)
                if trace != .Damaged {
                    continue
                }

                new_trace := connections_to_trace(connections)
                if new_trace == trace {
                    continue
                }
                updated = true

                mainboard_set(board, new_trace, x, y)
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
            trace, _ := mainboard_get(board, x, y)
            switch trace {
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

trace_to_connections :: proc(trace: Trace) -> bit_set[Connection] {
    switch trace {
    case .Obstruction: return {}
    case .Damaged: return {}
    case .Vertical: return {.Up, .Down}
    case .Horizontal: return {.Left, .Right}
    case .South_East: return {.Down, .Right}
    case .South_West: return {.Down, .Left}
    case .North_East: return {.Up, .Right}
    case .North_West: return {.Up, .Left}
    }
    unreachable()
}

trace_satisfies_connections :: proc(trace: Trace, connections: Connection_Set) -> bool {
    // 1) Must connect to any neighboring trace
    // 2) May only connect to damaged after neighboring traces have been
    //    satisfied

    trace_conns := trace_to_connections(trace)

    if card(connections.is_trace) > 2 {
        return false
    }

    if !(trace_conns >= connections.is_trace) {
        return false
    }

    for dir in connections.is_trace {
        if !(dir in trace_conns) {
            return false
        }
    }

    return trace_conns <= connections.set
}

mainboard_valid_trace :: proc(board: Mainboard, x, y: int) -> bool {
    return trace_satisfies_connections(mainboard_get(board, x, y))
}

Solver :: struct #all_or_none {
    using board: ^Mainboard,
    is_known: []bool,

    stack: [dynamic][2]int,
    using pos: struct { x, y: int },
    is_walked: []bool,
    just_backtracked: bool,
    walkable_count: int,
}

solver_create :: proc(board: ^Mainboard, allocator := context.allocator) -> Solver {
    obstruction_count := 0
    known := make([]bool, board.width*board.height, allocator)
    for y in 0..<board.height {
        for x in 0..<board.width {
            trace, _ := mainboard_get(board^, x, y)
            if trace != .Damaged {
                known[x+y*board.width] = true
            }

            if trace == .Obstruction {
                obstruction_count += 1
            }
        }
    }

    return {
        board = board,
        is_known = known,
        stack = make([dynamic][2]int, allocator),
        pos = {0, 0},
        is_walked = make([]bool, board.width*board.height, allocator),
        just_backtracked = false,
        walkable_count = board.width*board.height-obstruction_count,
    }
}

solver_destroy :: proc(solver: Solver) {
    delete(solver.is_known)
    delete(solver.stack)
    delete(solver.is_walked)
}

solver_log :: proc(solver: Solver) {
    mainboard_print(solver.board^)
    log.debugf("pos = %v,%v", solver.x, solver.y)
    // log.debugf("stack = %v", solver.stack)
    log.debugf("walked = %v/%v", slice.count(solver.is_walked, true), solver.walkable_count)
}

Peek :: struct #all_or_none {
    trace: Trace,
    is_known: bool,
    is_walked: bool,
    connections: Connection_Set,
}

solver_peek :: proc(solver: Solver) -> Peek {
    idx := solver.x+solver.y*solver.width
    return {
        solver.traces[idx],
        solver.is_known[idx],
        solver.is_walked[idx],
        solver.connections[idx]
    }
}

solver_valid_trace :: proc(solver: Solver) -> bool {
    valid_traces :: bit_set[Trace] {
        .Vertical,
        .Horizontal,
        .South_East,
        .South_West,
        .North_East,
        .North_West,
    }
    if !(solver.traces[solver.x+solver.y*solver.width] in valid_traces) {
        return false
    }
    valid := mainboard_valid_trace(solver.board^, solver.x, solver.y)
    return !solver.just_backtracked && valid
}

solver_set_trace :: proc(solver: ^Solver, trace: Trace) {
    assert(!solver.is_known[solver.x+solver.y*solver.width])
    mainboard_set(solver^, trace, solver.x, solver.y)
}

solver_backtrack :: proc(solver: ^Solver) {
    for {
        prev, ok := pop_safe(&solver.stack)
        assert(ok, "Uh oh, stinky")
        fmt.assertf(prev.x != solver.x || prev.y != solver.y, "Mam, you're on the same trace...")

        solver.just_backtracked = true

        // log.debugf("Backtrack from %v,%v to %v,%v", solver.x, solver.y, prev.x, prev.y)

        solver.is_walked[solver.x+solver.y*solver.width] = false
        if solver_peek(solver^).is_known {
            solver.x = prev.x
            solver.y = prev.y
            continue
        }

        solver_set_trace(solver, .Damaged)
        solver.x = prev.x
        solver.y = prev.y
        break
    }
}

solver_next_trace :: proc(solver: ^Solver) {
    peek := solver_peek(solver^)
    if peek.is_known {
        solver_backtrack(solver)
        return
    }

    trace := peek.trace
    for {
        trace = cast(Trace) (int(trace)+1)
        if int(trace) >= len(Trace) {
            solver_backtrack(solver)
            return
        }

        if trace_satisfies_connections(trace, peek.connections) {
            break
        }
    }

    solver.just_backtracked = false
    solver_set_trace(solver, trace)
}

solver_is_walked :: proc(solver: Solver, x, y: int) -> bool {
    if x < 0 || x >= solver.width || y < 0 || y >= solver.width {
        return true
    }
    return solver.is_walked[x+y*solver.width]
}

solver_walk_trace :: proc(solver: ^Solver) -> bool {
    walks := [Trace][2][2]int {
        .Obstruction = {},
        .Damaged     = {},
        .Vertical    = {{ 0, 1}, { 0, -1}},
        .Horizontal  = {{ 1, 0}, {-1,  0}},
        .South_East  = {{ 1, 0}, { 0,  1}},
        .South_West  = {{-1, 0}, { 0,  1}},
        .North_East  = {{ 1, 0}, { 0, -1}},
        .North_West  = {{-1, 0}, { 0, -1}},
    }

    for {
        solver.is_walked[solver.x+solver.y*solver.width] = true

        trace := solver_peek(solver^).trace
        delta := walks[trace]

        if trace == .Damaged {
            return true
        }

        if !solver_is_walked(solver^, solver.x+delta[0].x, solver.y+delta[0].y) {
            append(&solver.stack, {solver.x, solver.y})
            solver.x += delta[0].x
            solver.y += delta[0].y
        } else if !solver_is_walked(solver^, solver.x+delta[1].x, solver.y+delta[1].y) {
            append(&solver.stack, {solver.x, solver.y})
            solver.x += delta[1].x
            solver.y += delta[1].y
        } else {
            return false
        }
    }
}

solver_is_finished :: proc(solver: Solver) -> bool {
    return slice.count(solver.is_walked, true) >= solver.walkable_count
}

solver_run :: proc(solver: ^Solver) {
    // https://en.wikipedia.org/wiki/Backtracking
    // https://en.wikipedia.org/wiki/Sudoku_solving_algorithms#Backtracking

    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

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

    /*
       ALGORITHM
       1) invalid trace?
           1.1) increment
           1.2) invalid trace type -> backtrack
       2) walk trace
           2.1) try to walk onto unwalked trace
           2.2) fail to walk -> backtrack
     */

    for i := 0;; i += 1 {
        when ODIN_DEBUG {
            if i % 1000000 == 0 {
                log.debugf("iteration %v", i)
                log.debugf("walked = %v/%v", slice.count(solver.is_walked, true), solver.walkable_count)
            }
            // solver_log(solver^)
            // time.sleep(10*time.Millisecond)
        }

        if !solver_valid_trace(solver^) {
            solver_next_trace(solver);
            continue
        }

        if solver_walk_trace(solver) {
            continue
        }

        if solver_is_finished(solver^) {
            break
        }

        solver_backtrack(solver)
    }
}

main :: proc() {
    context.logger = log.create_console_logger()
    context.assertion_failure_proc = trace.assertion_failure_proc

    input_raw, err := os.read_entire_file("day9-input.txt", context.allocator)
    assert(err == nil)
    defer delete(input_raw)
    // input := string(input_raw)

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

    // input := """
    // ...#..
    // ......
    // F...F.
    // L..7..
    // ......
    // ...#..
    // """
    // _ = ""

    input := """
    ........
    ........
    ........
    ........
    ........
    ........
    ........
    ........
    """
    _ = ""

    board := mainboard_parse(input)
    defer delete(board.traces)

    mainboard_collapse(&board)

    fmt.printfln("Part 1: %v", mainboard_get_print_time(board))

    mainboard_print(board)

    solver := solver_create(&board)
    defer solver_destroy(solver)
    solver_run(&solver)

    fmt.println("Solved")
    mainboard_print(board)

    fmt.printfln("Part 2: %v", mainboard_get_print_time(board))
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
