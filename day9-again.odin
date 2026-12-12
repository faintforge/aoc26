package aoc26

import "base:runtime"
import "core:fmt"
import "core:math"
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

   UPDATED IDEA
   Run in three steps.
   - Set up initial state
   - Collapse all knowable variables
   - Backtracking guess-work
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
    satisfied_neighbors: Direction_Set,
    island: int,
}

OBSTRUCTION_ISLAND :: -42

INVALID_CELL :: Cell {
    domain = {},
    satisfied_neighbors = {},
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

Propagation :: struct #all_or_none {
    x, y: int,
}

Possible_Changes :: struct #all_or_none {
    x, y: int,
    changes: int,
}

Diff :: struct #all_or_none {
    x, y: int,
    dir: Direction,
}

Solver :: struct #all_or_none {
    width, height: int,
    cells: []Cell,
    // Could this be a set? Yes. Why isn't it. One word: determinism.
    forward_stack: [dynamic]Propagation,
    backtrack_stack: [dynamic]Diff,

    possible_changes: [dynamic]Possible_Changes,
}

solver_create :: proc(width, height: int, allocator := context.allocator) -> Solver {
    cells := make([]Cell, width*height, allocator)
    slice.fill(cells, {
        domain = ALL_DIRECTIONS,
        satisfied_neighbors = {},
        island = -1,
    })

    return {
        width = width,
        height = height,
        cells = cells,
        forward_stack = make([dynamic]Propagation, allocator),
        backtrack_stack = make([dynamic]Diff, allocator),
        possible_changes = make([dynamic]Possible_Changes, allocator),
    }
}

solver_destroy :: proc(solver: Solver) {
    delete(solver.cells)
    delete(solver.forward_stack)
    delete(solver.backtrack_stack)
    delete(solver.possible_changes)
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

hsv_to_rgb8 :: proc(hue, saturation, value: f32) -> (r, g, b: u8) {
    // https://en.wikipedia.org/wiki/HSL_and_HSV#HSV_to_RGB_alternative
    f :: proc(n, h, s, v: f32) -> f32 {
        k := math.mod(n + h/math.PI*3, 6)
        return v - v*s*max(0, min(k, 4-k, 1))
    }
    r = u8(math.round(f(5, hue, saturation, value) * 255))
    g = u8(math.round(f(3, hue, saturation, value) * 255))
    b = u8(math.round(f(1, hue, saturation, value) * 255))
    return r, g, b
}

solver_print :: proc(solver: Solver, color := true) {
    for y in 0..<solver.height {
        for x in 0..<solver.width {
            cell := solver.cells[x+y*solver.width]
            if color {
                if card(cell.domain) == 2 || cell.island == OBSTRUCTION_ISLAND {
                    ISLAND_FACTOR :: 2*math.PI / 10
                    r, g, b := hsv_to_rgb8(f32(cell.island)*ISLAND_FACTOR, 0.75, 1.0)
                    if cell.island == -1 {
                        r, g, b = 255, 255, 255
                    }
                    fmt.printf(
                        ansi.CSI + ansi.RESET + ansi.SGR +
                        ansi.CSI + ansi.FG_COLOR_24_BIT + ";%v;%v;%v" + ansi.SGR,
                        r, g, b)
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

solver_get_cell_neighbor :: proc(solver: Solver, x, y: int, direction: Direction) -> (cell: Cell, ok: bool) {
    offset := DIRECTION_VECTOR[direction]
    return solver_get_cell(solver, x+offset.x, y+offset.y)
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
            case '#': cell^ = {domain={}, satisfied_neighbors={}, island=OBSTRUCTION_ISLAND}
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

solver_collapse :: proc(solver: ^Solver) -> bool {
    // Collapse variables
    for {
        finished := true
        for y in 0..<solver.height {
            for x in 0..<solver.width {
                cell, _ := solver_get_cell_ptr(solver, x, y)
                new_state := cell^

                for dir in cell.domain {
                    neighbor, ok := solver_get_cell_neighbor(solver^, x, y, dir)
                    inverse := DIRECTION_INVERSE[dir]
                    if !ok || !(inverse in neighbor.domain) {
                        new_state.domain -= {dir}
                        continue
                    }

                    if cell_is_satisfied(neighbor) {
                        new_state.satisfied_neighbors += {dir}
                    }
                }

                if card(new_state.satisfied_neighbors) == 2 {
                    new_state.domain = new_state.satisfied_neighbors
                }

                if new_state != cell^ {
                    cell^ = new_state
                    finished = false
                }
            }
        }

        if finished {
            break
        }
    }

    // Find islands
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
    stack := make([dynamic][2]int, context.temp_allocator)

    island_count := 0
    for y in 0..<solver.height {
        for x in 0..<solver.width {
            cell, _ := solver_get_cell_ptr(solver, x, y)
            if !cell_is_satisfied(cell^) || cell.island >= 0 {
                continue
            }

            append(&stack, [2]int{x,y})
            for len(stack) > 0 {
                pos := pop(&stack)
                curr, ok := solver_get_cell_ptr(solver, pos.x, pos.y)
                assert(ok)
                if curr.island != -1 {
                    continue
                }

                curr.island = island_count

                for dir in curr.satisfied_neighbors {
                    offset := DIRECTION_VECTOR[dir]
                    append(&stack, pos+offset)
                }
            }

            island_count += 1
        }
    }

    return true
}

// solver_update_cell :: proc(solver: ^Solver, x, y: int, new_state: Cell) {
//     cell, ok := solver_get_cell_ptr(solver, x, y)
//     assert(ok, "don't update non-existant cells, please")
//
//     if cell.domain == new_state.domain &&
//         cell.island == new_state.island {
//         return
//     }
//
//     cell^ = new_state
//     append(&solver.backtrack_stack, {
//     })
//
//     // Propagate constraints
//     for dir in Direction {
//         offset := DIRECTION_VECTOR[dir]
//         if solver_is_in_bounds(solver^, x+offset.x, y+offset.y) {
//             append(&solver.forward_stack, {
//                 x+offset.x,
//                 y+offset.y,
//             })
//         }
//     }
// }
//
// // TODO: Break this up into smaller functions
// solver_apply_constraints_to_cell :: proc(solver: ^Solver, x, y: int) {
//     cell, ok := solver_get_cell_ptr(solver, x, y)
//     if !ok || cell.island == OBSTRUCTION_ISLAND {
//         return
//     }
//
//     constrained := cell^
//
//     constrained.satisfied_neighbors = {}
//     for dir in cell.domain {
//         inverse := DIRECTION_INVERSE[dir]
//         neighbor, ok := solver_get_cell_neighbor(solver^, x, y, dir)
//
//         // Rule 4
//         if !(ok && inverse in neighbor.domain) {
//             constrained.domain -= {dir}
//         }
//
//         // Rule 5 set up
//         if cell_is_satisfied(neighbor) && inverse in neighbor.domain {
//             constrained.satisfied_neighbors += {dir}
//         }
//     }
//
//     assert(card(constrained.satisfied_neighbors) <= 2)
//
//     // Rule 5
//     if card(constrained.satisfied_neighbors) == 2 {
//         constrained.domain = constrained.satisfied_neighbors
//     }
//
//     // Just became satisfied. Make sure neighbors aren't of the same island.
//     if !cell_is_satisfied(cell^) && cell_is_satisfied(constrained) {
//         neighboring_islands: [2]int
//         i := 0
//         for dir in constrained.domain {
//             neighbor, ok := solver_get_cell_neighbor(solver^, x, y, dir)
//             assert(ok)
//             neighboring_islands[i] = neighbor.island
//             i += 1
//         }
//
//         assert(neighboring_islands[0] == -1 || neighboring_islands[0] != neighboring_islands[1], "loop detected")
//     }
//
//     // Island coloring
//     if cell_is_satisfied(constrained) {
//         island := constrained.island
//         if island == -1 {
//             island = solver.island_id
//         }
//
//         for dir in constrained.domain {
//             neighbor, ok := solver_get_cell_neighbor(solver^, x, y, dir)
//             assert(ok, "satisfied cell must have 2 valid neighbors")
//             if neighbor.island == -1 {
//                 continue
//             }
//             island = min(island, neighbor.island)
//         }
//
//         if island == solver.island_id {
//             solver.island_id += 1
//         }
//
//         constrained.island = island
//     }
//
//     // TODO: First, make it exist. Then, make it good. This dynamic array
//     // implementation is disgusting, I know, but it allows for faster
//     // iteration.
//     for choice, i in solver.possible_changes {
//         if choice.x != x || choice.y != y {
//             continue
//         }
//
//         ordered_remove(&solver.possible_changes, i)
//         break
//     }
//
//     if !cell_is_satisfied(cell^) {
//         changes := Possible_Changes {
//             x = x,
//             y = y,
//             changes = card(cell.domain - cell.satisfied_neighbors),
//         }
//
//         inserted := false
//         for choice, i in solver.possible_changes {
//             if changes.changes < choice.changes {
//                 inject_at(&solver.possible_changes, i, changes)
//                 inserted = true
//                 break
//             }
//         }
//
//         if !inserted {
//             append(&solver.possible_changes, changes)
//         }
//     }
//
//     solver_update_cell(solver, x, y, constrained)
// }
//
// solver_apply_constraints_to_all :: proc(solver: ^Solver) {
//     for y in 0..<solver.height {
//         for x in 0..<solver.width {
//             append(&solver.forward_stack, {x, y})
//             // solver_apply_constraints_to_cell(solver, x, y)
//         }
//     }
// }
//
// solver_step :: proc(solver: ^Solver) {
//     update, ok := pop_safe(&solver.forward_stack)
//     if !ok {
//         return
//     }
//
//     solver_apply_constraints_to_cell(solver, update.x, update.y)
// }

main :: proc() {
    input_raw, err := os.read_entire_file("day9-input.txt", context.allocator)
    assert(err == nil)
    defer delete(input_raw)
    input := string(input_raw)

    // input := """
    // ...#..
    // ......
    // F...F.
    // L..7..
    // ......
    // ...#..
    // """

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

    // input := """
    // .-.
    // |#|
    // .-.
    // """

    solver := solver_from_string(input)
    defer solver_destroy(solver)

    fmt.println("Initial")
    solver_print(solver)

    solver_collapse(&solver)

    fmt.println("Collapsed")
    solver_print(solver)

    // solver_apply_constraints_to_all(&solver)

    // i := 0
    // for len(solver.forward_stack) > 0 {
    //     solver_step(&solver)
    //     i += 1
    // }

    // fmt.println("Post")
    // solver_print(solver)
    // fmt.printfln("Iterations: %v", i)
    // fmt.printfln("Max island id: %v", solver.island_id)
    // fmt.println()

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
        solver_collapse(&solver)
        testing.expect_value(t, solver_calculate_print_time(solver), unit.expected)
        solver_destroy(solver)
    }
}
