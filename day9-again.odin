package aoc26

import "base:runtime"
import "core:fmt"
import "core:log"
import "core:math"
import "core:os"
import "core:slice"
import "core:strings"
import "core:terminal/ansi"
import "core:testing"

/*
   GENERAL IDEA
   Backtracking constrint solver which uses islands of connected, satisfied
   variables to find closed loops. A min-heap keeps track of variables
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
    values: Direction_Set,
    island: int,
}

OBSTRUCTION_ISLAND :: -42

INVALID_CELL :: Cell {
    domain = {},
    satisfied_neighbors = {},
    values = {},
    island = min(int),
}

cell_is_satisfied :: proc(cell: Cell) -> bool {
    return card(cell.domain) == 2 || cell.island == OBSTRUCTION_ISLAND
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

Snapshot :: struct #all_or_none {
    x, y: int,
    old_cell: Cell,
    from_propagation: bool,
}

Solver :: struct #all_or_none {
    width, height: int,
    cells: []Cell,
    backtrack_stack: [dynamic]Snapshot,
    island_count: int,
    obstruction_count: int,
}

solver_create :: proc(width, height: int, allocator := context.allocator) -> Solver {
    cells := make([]Cell, width*height, allocator)
    slice.fill(cells, {
        domain = ALL_DIRECTIONS,
        satisfied_neighbors = {},
        values = {},
        island = -1,
    })

    return {
        width = width,
        height = height,
        cells = cells,
        backtrack_stack = make([dynamic]Snapshot, allocator),
        island_count = 0,
        obstruction_count = 0,
    }
}

solver_destroy :: proc(solver: Solver) {
    delete(solver.cells)
    delete(solver.backtrack_stack)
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

solver_get_cell_ptr :: proc(solver: ^Solver, x, y: int) -> (cell: ^Cell, ok: bool) {
    if !solver_is_in_bounds(solver^, x, y) {
        return nil, false
    }
    return &solver.cells[x+y*solver.width], true
}


solver_get_cell_neighbor :: proc(solver: Solver, x, y: int, direction: Direction) -> (cell: Cell, ok: bool) {
    offset := DIRECTION_VECTOR[direction]
    return solver_get_cell(solver, x+offset.x, y+offset.y)
}

solver_get_cell_neighbor_ptr :: proc(solver: ^Solver, x, y: int, direction: Direction) -> (cell: ^Cell, ok: bool) {
    offset := DIRECTION_VECTOR[direction]
    return solver_get_cell_ptr(solver, x+offset.x, y+offset.y)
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
            case '#':
                cell^ = {
                    domain={},
                    satisfied_neighbors={},
                    values={},
                    island=OBSTRUCTION_ISLAND
                }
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
                if cell.island == OBSTRUCTION_ISLAND {
                    solver.obstruction_count += 1
                    continue
                }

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
    solver.island_count = island_count

    // Entropy
    for y in 0..<solver.height {
        for x in 0..<solver.width {
            cell, _ := solver_get_cell_ptr(solver, x, y)
            if cell_is_satisfied(cell^) {
                continue
            }

            entropy := cell.domain - cell.satisfied_neighbors
            for dir in entropy {
                cell.values += {dir}
            }
        }
    }

    return true
}

solver_apply_constraints :: proc(solver: ^Solver, x, y: int) -> bool {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
    stack := make([dynamic][2]int, context.temp_allocator)
    for dir in Direction {
        append(&stack, [2]int{x,y}+DIRECTION_VECTOR[dir])
    }

    for len(stack) > 0 {
        pos := pop(&stack)
        cell, ok := solver_get_cell_ptr(solver, pos.x, pos.y)
        if !ok {
            continue
        }

        constrained := cell^

        // Only connect to connecting neighbors
        for dir in Direction {
            neighbor, neighbor_ok := solver_get_cell_neighbor(solver^, pos.x, pos.y, dir)
            if !neighbor_ok || !(DIRECTION_INVERSE[dir] in neighbor.domain) {
                constrained.domain -= {dir}
                constrained.values -= {dir}
                continue
            }

            if cell_is_satisfied(neighbor) {
                constrained.satisfied_neighbors += {dir}
                constrained.values -= {dir}
            }
        }

        // Only have two satisfied neighbors
        nr_satisfied_neighbors := card(constrained.satisfied_neighbors)
        if nr_satisfied_neighbors > 2 {
            solver_print(solver^)
            log.debug(pos)
        }
        assert(nr_satisfied_neighbors <= 2)
        if nr_satisfied_neighbors == 2 {
            constrained.domain = constrained.satisfied_neighbors
        }

        if cell_is_satisfied(constrained) {
            // Just satisfied. Pick an island.
            if !cell_is_satisfied(cell^) {
                fmt.assertf(constrained.island == -1, "cell %v already has an island: %v", pos, cell)

                if nr_satisfied_neighbors == 2 {
                    // No loops. Don't connect island to itself.
                    islands: [dynamic; 2]int
                    for dir in constrained.satisfied_neighbors {
                        neighbor, neighbor_ok := solver_get_cell_neighbor(solver^, pos.x, pos.y, dir)
                        assert(neighbor_ok)
                        append(&islands, neighbor.island)
                    }

                    if islands[0] == islands[1] {
                        // log.debug("Loop detected", pos)
                        return false
                    }

                    constrained.island = min(islands[0], islands[1])
                } else if nr_satisfied_neighbors == 1 {
                    for dir in constrained.satisfied_neighbors {
                        neighbor, neighbor_ok := solver_get_cell_neighbor(solver^, pos.x, pos.y, dir)
                        assert(neighbor_ok)
                        constrained.island = neighbor.island
                    }
                } else {
                    constrained.island = solver.island_count
                    solver.island_count += 1
                }
            } else {
                // Join with other islands
                assert(constrained.island != -1)
                for dir in cell.satisfied_neighbors {
                    neighbor, neighbor_ok := solver_get_cell_neighbor(solver^, pos.x, pos.y, dir)
                    assert(neighbor_ok)

                    constrained.island = min(neighbor.island, constrained.island)
                }
            }
        }

        // Propagate to neighbors
        if constrained != cell^ {
            append(&solver.backtrack_stack, {
                x = pos.x,
                y = pos.y,
                old_cell = cell^,
                from_propagation = true,
            })
            cell^ = constrained

            for dir in Direction {
                append(&stack, pos+DIRECTION_VECTOR[dir])
            }
            append(&stack, pos)
        }
    }

    return true
}

solver_is_consistent :: proc(solver: Solver) -> bool {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
    visited := make([]bool, solver.width*solver.height, context.temp_allocator)

    x, y := 0, 0
    for {
        cell, ok := solver_get_cell(solver, x, y)
        if !ok ||
            visited[x+y*solver.width] ||
            card(cell.domain) != 2 ||
            card(cell.satisfied_neighbors) != 2 ||
            cell.domain != cell.satisfied_neighbors ||
            cell.island != 0 {
            // log.debug("One of a lot of shit", x, y, cell, visited[x+y*solver.width])
            return false
        }

        visited[x+y*solver.width] = true

        if slice.count(visited, true) == solver.width*solver.height - solver.obstruction_count {
            return true
        }

        prev_x, prev_y := x, y
        offsets_added := 0
        for dir in cell.domain {
            offset := DIRECTION_VECTOR[dir]
            if visited[x+offset.x+(y+offset.y)*solver.width] {
                continue
            }

            x += offset.x
            y += offset.y
            break
        }

        if prev_x == x && prev_y == y {
            // log.debug("Failed to move!")
            return false
        }
    }
}

solver_backtrack :: proc(solver: ^Solver) {
    for {
        snap, ok := pop_safe(&solver.backtrack_stack)
        if !ok {
            panic("What do we do now?")
        }

        cell, cell_ok := solver_get_cell_ptr(solver, snap.x, snap.y)
        assert(cell_ok)
        cell^ = snap.old_cell

        if !snap.from_propagation {
            break
        }
    }
}

solver_step :: proc(solver: ^Solver) -> bool {
    // Find a cell with minimum entropy. This could be optimized if need be.
    best_option := [2]int {-1, -1}
    best_entropy := max(int)
    outer: for y in 0..<solver.height {
        for x in 0..<solver.width {
            cell, _ := solver_get_cell(solver^, x, y)
            if cell_is_satisfied(cell) || card(cell.values) == 0 {
                continue
            }

            if card(cell.values) < best_entropy {
                best_entropy = card(cell.values)
                best_option = {x, y}

                if best_entropy == 1 {
                    break outer
                }
            }
        }
    }
    x, y := best_option.x, best_option.y

    cell, ok := solver_get_cell_ptr(solver, x, y)
    if !ok {
        if solver_is_consistent(solver^) {
            fmt.println("Consistent!")
            return true
        } else {
            // solver_backtrack(solver)
            panic("We haven't learned this yet!")
        }
    }

    // Choosing which option to take could use some more sophisticated
    // heuristic if optimization is needed.
    option: Direction
    for dir in cell.values {
        option = dir
        break
    }

    cell.values -= {option}
    append(&solver.backtrack_stack, {
        x = x,
        y = y,
        old_cell = cell^,
        from_propagation = false,
    })

    cell.domain -= {option}
    fmt.assertf(card(cell.satisfied_neighbors) == 1, "%v %v %v", cell, x, y)
    for dir in cell.satisfied_neighbors {
        neighbor, ok := solver_get_cell_neighbor(solver^, x, y, dir)
        fmt.assertf(ok && neighbor.island != -1, "%v %v %v", cell, x, y)
        cell.island = neighbor.island
    }

    if !solver_apply_constraints(solver, x, y) {
        fmt.printfln("Removing %v at %v,%v was not a valid choice", option, x, y)
        solver_backtrack(solver)
    } else {
        fmt.printfln("Removing %v at %v,%v was a valid choice", option, x, y)
    }

    return false
}

main :: proc() {
    context.logger = log.create_console_logger()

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

    solver := solver_from_string(input)
    defer solver_destroy(solver)

    fmt.println("Initial")
    solver_print(solver)

    solver_collapse(&solver)
    fmt.println("Collapsed")
    solver_print(solver)

    fmt.printfln("Part 1: %v", solver_calculate_print_time(solver))

    for i := 0;; i += 1{
        fmt.println("Step", i)
        if solver_step(&solver) {
            break
        }
        // fmt.println("Stepped")
        // solver_print(solver)
    }

    solver_print(solver)
    fmt.printfln("Part 2: %v", solver_calculate_print_time(solver))

    // for y in 0..<solver.height {
    //     for x in 0..<solver.width {
    //         fmt.printf("%v ", card(solver.cells[x+y*solver.width].values))
    //     }
    //     fmt.println()
    // }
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
