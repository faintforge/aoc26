package aoc26

import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:terminal/ansi"
import "core:testing"

/*
   GENERAL IDEA
   Backtracking constrint solver which uses islands of connected, satisfied
   variables to find closed loops. A min heap keeps track of variables
   with smallest domains to minimize amount of checked branches.

   CONSTRAINTS
   1. No island may connect to itself (single closed loop)
   2. Variable must have >= 2 values
   3. Variable with exactly 2 values is satisfied
   4. Variable must share exactly 1 value with 2 neighboring variables
   5. Variable with 2 satisfied neighbors is satisfiedly connected.
      Removing all other connections.
 */

Direction :: enum {
    Up,
    Down,
    Left,
    Right,
}

Direction_Set :: distinct bit_set[Direction]

ALL_DIRECTIONS :: Direction_Set {.Up, .Down, .Left, .Right}

@(rodata)
DIRECTION_VECTOR := [Direction][2]int {
    .Up = {0, -1},
    .Down = {0, 1},
    .Left = {-1, 0},
    .Right = {1, 0},
}

@(rodata)
DIRECTION_INVERSE := [Direction]Direction {
    .Up = .Down,
    .Down = .Up,
    .Left = .Right,
    .Right = .Left,
}

Cell :: struct #all_or_none {
    domain: Direction_Set,
    island: int,
}

OBSTRUCTION_ISLAND :: -42

INVALID_CELL :: Cell {
    domain = {},
    island = min(int),
}

cell_is_satisfied :: proc(cell: Cell) -> bool {
    return card(cell.domain) == 2
}

cell_to_rune :: proc(cell: Cell) -> rune {
    if cell.island == OBSTRUCTION_ISLAND {
        // return '▇'
        // return ' '
        return '·'
    }

    switch cell.domain {
    case {}: return ' '

    case {.Up}: return '╵'
    case {.Down}: return '╷'
    case {.Left}: return '╴'
    case {.Right}: return '╶'

    case {.Up, .Down}: return '│'
    case {.Left, .Right}: return '─'
    case {.Up, .Left}: return '┘'
    case {.Up, .Right}: return '└'
    case {.Down, .Left}: return '┐'
    case {.Down, .Right}: return '┌'

    case {.Up, .Down, .Left}: return '┤'
    case {.Up, .Down, .Right}: return '├'
    case {.Up, .Left, .Right}: return '┴'
    case {.Down, .Left, .Right}: return '┬'

    case {.Up, .Down, .Left, .Right}: return '┼'
    }

    panic("How'd we get here?")
}

Solver :: struct #all_or_none {
    width, height: int,
    cells: []Cell,
    island_id: int,
}

solver_create :: proc(width, height: int, allocator := context.allocator) -> Solver {
    cells := make([]Cell, width*height, allocator)
    slice.fill(cells, {
        domain = ALL_DIRECTIONS,
        island = -1,
    })

    return {
        width = width,
        height = height,
        cells = cells,
        island_id = 0,
    }
}

solver_destroy :: proc(solver: Solver) {
    delete(solver.cells)
}

solver_calculate_print_time :: proc(solver: Solver) -> int {
    time := 0
    for y in 0..<solver.height {
        for x in 0..<solver.width {
            cell, ok := solver_get_cell(solver, x, y)
            assert(ok, "something is really wrong")

            position_factor := 1+y+x*1000

            trace_time := 0
            switch cell.domain {
            case {.Up, .Down}: trace_time = 2
            case {.Left, .Right}: trace_time = 3
            case {.Down, .Right}: trace_time = 5
            case {.Down, .Left}: trace_time = 7
            case {.Up, .Right}: trace_time = 11
            case {.Up, .Left}: trace_time = 13
            }

            time += trace_time * position_factor
        }
    }
    return time
}

solver_print :: proc(solver: Solver, color := true) {
    for y in 0..<solver.height {
        for x in 0..<solver.width {
            cell := solver.cells[x+y*solver.width]
            if color {
                if card(cell.domain) == 2 || cell.island == OBSTRUCTION_ISLAND {
                    fmt.print(ansi.CSI + ansi.RESET + ansi.SGR)
                } else {
                    fmt.print(ansi.CSI + ansi.FAINT + ";" + ansi.FG_WHITE + ansi.SGR)
                }
            }

            fmt.print(cell_to_rune(cell))
        }
        fmt.println()
    }
    fmt.print(ansi.CSI + ansi.RESET + ansi.SGR)
}

solver_is_in_bounds :: proc(solver: Solver, x, y: int) -> bool {
    return x >= 0 && x < solver.width && y >= 0 && y < solver.height
}

solver_get_cell :: proc(solver: Solver, x, y: int) -> (cell: Cell, ok: bool) {
    if !solver_is_in_bounds(solver, x, y) {
        return INVALID_CELL, false
    }
    return solver.cells[x+y*solver.width], true
}

solver_get_cell_ptr :: proc(solver: ^Solver, x, y: int) -> (cell: ^Cell, ok: bool) {
    if !solver_is_in_bounds(solver^, x, y) {
        return nil, false
    }
    return &solver.cells[x+y*solver.width], true
}

solver_from_string :: proc(str: string, allocator := context.allocator) -> Solver {
    trimmed := strings.trim_space(str)

    width := strings.index_byte(trimmed, '\n')
    if width == -1 { width = len(trimmed) }
    height := strings.count(trimmed, "\n") + 1

    solver := solver_create(width, height, allocator)

    it := trimmed
    y := 0
    for line in strings.split_lines_iterator(&it) {
        assert(len(line) == width, "expected rectangular input")
        for c, x in line {
            cell, ok := solver_get_cell_ptr(&solver, x, y)
            assert(ok, "how'd this even happen?")
            switch c {
            case '#': cell^ = {domain={}, island=OBSTRUCTION_ISLAND}
            case '.':
            case '|': cell.domain = {.Up, .Down}
            case '-': cell.domain = {.Left, .Right}
            case 'F': cell.domain = {.Down, .Right}
            case '7': cell.domain = {.Down, .Left}
            case 'L': cell.domain = {.Up, .Right}
            case 'J': cell.domain = {.Up, .Left}
            case: panic("invalid character in input")
            }
        }

        y += 1
    }

    return solver
}

solver_update_cell :: proc(solver: ^Solver, x, y: int, new_state: Cell) {
    cell, ok := solver_get_cell_ptr(solver, x, y)
    assert(ok, "don't update non-existant cells, please")

    if cell^ == new_state {
        return
    }

    cell^ = new_state

    // Propagate constraints
    for dir in Direction {
        offset := DIRECTION_VECTOR[dir]
        solver_apply_constraints_to_cell(solver, x+offset.x, y+offset.y)
    }
}

solver_apply_constraints_to_cell :: proc(solver: ^Solver, x, y: int) {
    cell, ok := solver_get_cell_ptr(solver, x, y)
    if !ok {
        return
    }

    constrained := cell^

    satisfied_connected_neighbors: Direction_Set
    for dir in cell.domain {
        offset := DIRECTION_VECTOR[dir]
        inverse := DIRECTION_INVERSE[dir]

        neighbor, ok := solver_get_cell(solver^, x+offset.x, y+offset.y)

        // Rule 4
        if !(ok && inverse in neighbor.domain) {
            constrained.domain -= {dir}
        }

        // Rule 5 set up
        if cell_is_satisfied(neighbor) && inverse in neighbor.domain {
            satisfied_connected_neighbors += {dir}
        }
    }

    assert(card(satisfied_connected_neighbors) <= 2)

    // Rule 5
    if card(satisfied_connected_neighbors) == 2 {
        constrained.domain = satisfied_connected_neighbors
    }

    solver_update_cell(solver, x, y, constrained)
}

solver_apply_constraints_to_all :: proc(solver: ^Solver) {
    for y in 0..<solver.height {
        for x in 0..<solver.width {
            solver_apply_constraints_to_cell(solver, x, y)
        }
    }
}

main :: proc() {
    // input_raw, err := os.read_entire_file("day9-input.txt", context.allocator)
    // assert(err == nil)
    // defer delete(input_raw)
    // input := string(input_raw)

    // input := """
    // ...#..
    // ......
    // F...F.
    // L..7..
    // ......
    // ...#..
    // """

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

    solver := solver_from_string(input)
    defer solver_destroy(solver)

    fmt.println("Pre")
    solver_print(solver)

    solver_apply_constraints_to_all(&solver)

    fmt.println("Post")
    solver_print(solver)

    fmt.printfln("Part 1: %v", solver_calculate_print_time(solver))
}

@(test)
part1_works :: proc(t: ^testing.T) {
    cases := [?]struct {
        input: string,
        expected: int,
    } {
        {
            input = """
            F-7
            |#|
            L-J
            """,
            expected = 50104,
        },
        {
            input = """
            ...#..
            ......
            F...F.
            L..7..
            ......
            ...#..
            """,
            expected = 290521,
        },
        {
            input = """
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
            """,
            expected = 1853455,
        },
    }

    for unit in cases {
        solver := solver_from_string(unit.input)
        solver_apply_constraints_to_all(&solver)
        testing.expect_value(t, solver_calculate_print_time(solver), unit.expected)
        solver_destroy(solver)
    }
}
