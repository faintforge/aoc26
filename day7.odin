package aoc26

import "base:runtime"
import "core:fmt"
import "core:log"
import "core:mem"
import "core:os"
import "core:slice"
import "core:sort"
import "core:strconv"
import "core:strings"
import "core:testing"

Location_Type :: enum {
    Unknown,
    Fixed,   // is at x,y
    Between, // is between A and B
    Offset,  // is dx,dy from A
}

Location :: struct #all_or_none {
    type: Location_Type,
    x, y: int,
    from: string,
    to: string,
    is_known: bool,
}

parse_coords :: proc(input: string) -> (x, y: int) {
    delim := strings.index_byte(input, ',')
    ix, ok_x := strconv.parse_int(input[:delim])
    assert(ok_x)
    iy, ok_y := strconv.parse_int(input[delim+1:])
    assert(ok_y)
    return ix, iy
}

parse_locations :: proc(input: string, allocator := context.allocator) -> map[string][dynamic]Location {
    locs := make(map[string][dynamic]Location, allocator)

    it := strings.trim_space(input)
    for line in strings.split_lines_iterator(&it) {
        if len(line) == 0 {
            continue
        }

        runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        parts := strings.split(line, " ", context.temp_allocator)

        label := parts[0]
        assert(parts[1] == "is")

        loc: Location
        switch parts[2] {
        case "between":
            assert(len(parts) == 6)
            assert(parts[4] == "and")
            loc = {
                type = .Between,
                x = 0,
                y = 0,
                from = parts[3],
                to = parts[5],
                is_known = false,
            }
        case "at":
            assert(len(parts) == 4)
            x, y := parse_coords(parts[3])
            loc = {
                type = .Fixed,
                x = x,
                y = y,
                from = "",
                to = "",
                is_known = true,
            }
        }

        if parts[2][0] == '+' || parts[2][0] == '-' {
            assert(len(parts) == 5)
            assert(parts[3] == "from")
            x, y := parse_coords(parts[2])
            loc = {
                type = .Offset,
                x = x,
                y = y,
                from = parts[4],
                to = "",
                is_known = false,
            }
        }

        if !(label in locs) {
            locs[label] = make([dynamic]Location, allocator)
        }
        fmt.ensuref(loc.type != .Unknown, "Invalid location: %v", line)
        append(&locs[label], loc)
    }

    return locs
}

get_location :: proc(label: string, locs: map[string]Location) -> (x, y: int) {
    loc, ok := locs[label]
    fmt.ensuref(ok, "%v is not a valid location label", label)

    switch loc.type {
    case .Unknown: unreachable()
    case .Between:
        x0, y0 := get_location(loc.from, locs)
        x1, y1 := get_location(loc.to, locs)
        loc.x = (x1 + x0) / 2
        loc.y = (y1 + y0) / 2
        loc.is_known = true
        log.debug(label, loc)
    case .Offset:
        x0, y0 := get_location(loc.from, locs)
        log.debug(label, loc, x0, y0)
        loc.x += x0
        loc.y += y0
        loc.is_known = true
        log.debug(label, loc)
    case .Fixed:
        log.debug(label, loc)
        assert(loc.is_known)
    }

    return loc.x, loc.y
}

Vec2 :: distinct [2]f32

Matrix :: struct {
    size: int,
    // row by column layout
    data: []f32,
    label_ids: []string,
    rhs_vector: []Vec2,
}

matrix_invert :: proc(mat: Matrix, allocator := context.allocator) -> []f32 {
    // Implemented according to the following wikipedia article:
    // https://en.wikipedia.org/wiki/Gaussian_elimination

    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    inverse := make([]f32, mat.size*mat.size, allocator)
    src := slice.clone(mat.data, context.temp_allocator)
    tmp_row := make([]f32, mat.size, context.temp_allocator)
    n := mat.size

    for i in 0..<n {
        inverse[i+i*n] = 1
    }

    // Turn into echelon form
    for diag in 0..<n {
        pivot_row := -1
        pivot_elem: f32 = 0
        for row in diag..<n {
            elem := src[diag + row*n]
            if pivot_elem < elem {
                pivot_row = row
                pivot_elem = elem
            }
        }
        // No pivot found (I think this means the matrix doesn't have an
        // inverse)
        if pivot_row == -1 {
            delete(inverse)
            return nil
        }

        // Swap pivot row to top
        if pivot_row != diag {
            copy(tmp_row, src[pivot_row*n:][:n])
            copy(src[pivot_row*n:][:n], src[diag*n:][:n])
            copy(src[diag*n:][:n], tmp_row)

            copy(tmp_row, inverse[pivot_row*n:][:n])
            copy(inverse[pivot_row*n:][:n], inverse[diag*n:][:n])
            copy(inverse[diag*n:][:n], tmp_row)
            pivot_row = diag
        }

        // Make pivot only row with non-zero in the column
        for row in pivot_row+1..<n {
            factor := src[diag + row*n] / pivot_elem
            for col in 0..<n {
                src[col + row*n] -= src[col + pivot_row*n] * factor
                inverse[col + row*n] -= inverse[col + pivot_row*n] * factor
            }
        }
    }

    for diag := n-1; diag >= 0; diag -= 1{
        // Reduce
        pivot_elem := src[diag + diag*n]
        for row in 0..<diag {
            factor := src[diag + row*n] / pivot_elem
            for col in 0..<n {
                src[col + row*n] -= src[col + diag*n] * factor
                inverse[col + row*n] -= inverse[col + diag*n] * factor
            }
        }

        // Normalize
        for col in 0..<n {
            src[col + diag*n] /= pivot_elem
            inverse[col + diag*n] /= pivot_elem
        }
    }

    return inverse
}

matrix_vec_mul :: proc(n: int, mat: []f32, vec: []Vec2, allocator := context.allocator) -> []Vec2 {
    assert(len(mat) == n*n)
    assert(len(vec) == n)

    result := make([]Vec2, n)
    for row in 0..<n {
        for col in 0..<n {
            result[row] += mat[row*n + col]*vec[col]
        }
    }
    return result
}

locations_to_matrix :: proc(locations: map[string][dynamic]Location) -> Matrix {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    entries, _ := slice.map_entries(locations, context.temp_allocator)
    slice.sort_by_cmp(entries, proc(lhs, rhs: slice.Map_Entry(string, [dynamic]Location)) -> slice.Ordering {
        return slice.Ordering(sort.compare_strings(lhs.key, rhs.key))
    })

    ids := make([dynamic]string)
    id_map := make(map[string]int, context.temp_allocator)
    for entry, i in entries {
        _, value_ptr, just_inserted, _ := map_entry(&id_map, entry.key)
        if just_inserted {
            value_ptr^ = len(ids)
            append(&ids, entry.key)
        }
        for equation in entry.value {
            switch equation.type {
            case .Unknown: panic("Ew")
            case .Fixed:
            case .Between:
                _, value_ptr, just_inserted, _ = map_entry(&id_map, equation.from)
                if just_inserted {
                    value_ptr^ = len(ids)
                    append(&ids, equation.from)
                }
                _, value_ptr, just_inserted, _ = map_entry(&id_map, equation.to)
                if just_inserted {
                    value_ptr^ = len(ids)
                    append(&ids, equation.to)
                }
            case .Offset:
                _, value_ptr, just_inserted, _ = map_entry(&id_map, equation.from)
                if just_inserted {
                    value_ptr^ = len(ids)
                    append(&ids, equation.from)
                }
            }
        }
    }

    mat := Matrix {
        size = len(ids),
        data = make([]f32, len(ids)*len(ids)),
        rhs_vector = make([]Vec2, len(ids)),
        label_ids = ids[:],
    }
    row := 0
    for entry, i in entries {
        label_id := id_map[entry.key]
        for equation in entry.value {
            switch equation.type {
            case .Unknown: panic("This isn't supposed to happen")
            case .Fixed:
                // A = (x,y)
                mat.data[row*mat.size + label_id] = 1
                mat.rhs_vector[row] = {f32(equation.x), f32(equation.y)}
            case .Between:
                // A = (B+C)/2 => 2A-B-C = (0,0)
                from_id := id_map[equation.from]
                to_id := id_map[equation.to]
                mat.data[row*mat.size + label_id] = 2
                mat.data[row*mat.size + from_id] = -1
                mat.data[row*mat.size + to_id] = -1
            case .Offset:
                // A = B+(dx,dy) => A-B = (dx,dy)
                from_id := id_map[equation.from]
                mat.data[row*mat.size + label_id] = 1
                mat.data[row*mat.size + from_id] = -1
                mat.rhs_vector[row] = {f32(equation.x), f32(equation.y)}
            }

            row += 1
        }
    }

    return mat
}

find_cycles :: proc(locs: map[string][dynamic]Location) {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    visited := make([]bool, len())
}

main :: proc() {
    when ODIN_DEBUG {
        track: mem.Tracking_Allocator
        mem.tracking_allocator_init(&track, context.allocator)
        context.allocator = mem.tracking_allocator(&track)

        defer {
            if len(track.allocation_map) > 0 {
                fmt.eprintf("=== %v allocations not freed: ===\n", len(track.allocation_map))
                for _, entry in track.allocation_map {
                    fmt.eprintf("- %v bytes @ %v\n", entry.size, entry.location)
                }
            }
            if len(track.bad_free_array) > 0 {
                fmt.eprintf("=== %v incorrect frees: ===\n", len(track.bad_free_array))
                for entry in track.bad_free_array {
                    fmt.eprintf("- %p @ %v\n", entry.memory, entry.location)
                }
            }
            mem.tracking_allocator_destroy(&track)
        }

        context.logger = log.create_console_logger()
        defer log.destroy_console_logger(context.logger)
    }

    // input_raw, err := os.read_entire_file("day7-input.txt", context.allocator)
    // assert(err == nil)
    // defer delete(input_raw)
    // input := string(input_raw)

    // input := """
    // A is at 0,0
    // D is at 2,0
    //
    // A is between B and C
    // D is between B and E
    // C is between D and E
    // """
    // _ = ""

    input := """
    A is +0,+0 from B
    B is +0,+0 from A
    C is at 12,34
    """
    _ = ""

    /*
       PART 2 THOUGHTS
       We need to keep the duplicates, calculate *all* locations, and if we
       reach something without a label, we prune everything dependant on it.

       UPDATE
       Okay, so they're being annoying. They've given us a MASSIVE equation
       system and now we have to solve including some unknowns. I suspect it'll
       be fairly hard but not impossible. A matrix *should* do the trick, if
       I'm not understanding this whole problem wrong.

       Here's my thought process: if a non-registered label is only referenced
       once, the label referencing it can be removed for it has no solutions.
       After that we should have all needed information to create a big matrix
       that should (hopefully) have an inverse.

       Location as equations
        A is at X, Y         => A = (X,Y)
        A is X,Y from B      => A = B+(X,Y) => A-B+(X,Y) = 0
        A is between B and C => A = B+(C-B)/2 => (B+C)/2

       Example system of equations
       a = (0,0)                 =>  1a+0b+0c+0d+0e = (0,0)
       d = (2,0)                 =>  0a+0b+0c+1d+0e = (2,0)
       a = (b+c)/2 => b+c-2a = 0 => -2a+1b+1c+0d+0e = (0,0)
       d = (b+e)/2 => b+e-2d = 0 =>  0a+1b+0c-2d+1e = (0,0)
       c = (d+e)/2 => d+e-2c = 0 =>  0a+0b-2c+1d+1e = (0,0)

       Expressed as a matrix
         a   b   c   d   e
       [ 1,  0,  0,  0,  0] = (0,0)
       [ 0,  0,  0,  1,  0] = (2,0)
       [-2,  1,  1,  0,  0] = (0,0)
       [ 0,  1,  0, -2,  1] = (0,0)
       [ 0,  1, -2,  1,  1] = (0,0)

       UPDATE
       Input has no matrix (not surprised but worth a shot). Now I need to
       figure out some criteria for eliminating labels which are circular. How
       would I do this? I have absolutely no clue.

       Perhaps a dependency graph could be useful. If I make every label a
       vertex and every dependance an edge I should be able to find circual
       dependance.

       Hold on, the input is already a directed graph. I should be able to just
       loop over all the values in the parsed location map and use that to find
       cycles. Since we're visiting every single label/vertex, if we find a
       cycle, it means we're in an island and can just remove all labels in the
       current recursion stack. I'm *farily* certain any other island won't
       matter because only cycles do not have a valid solution.
     */

    log.debug("Parsing locations")
    locs := parse_locations(input)
    defer {
        for _, v in locs {
            delete(v)
        }
        delete(locs)
    }

    log.debug("Finding cycles")
    find_cycles(locs)

    log.debug("Converting to matrix")
    mat := locations_to_matrix(locs)
    defer {
        delete(mat.data)
        delete(mat.label_ids)
        delete(mat.rhs_vector)
    }

    log.debug("Finding inverse matrix")
    inverse := matrix_invert(mat)
    defer delete(inverse)
    if inverse == nil {
        log.error("Matrix has no inverse")
        return
    }

    log.debug("Multiplying")
    answer := matrix_vec_mul(mat.size, inverse, mat.rhs_vector)
    defer delete(answer)

    fmt.println(answer)

    // for row in 0..<mat.size {
    //     for col in 0..<mat.size {
    //         fmt.printf("% 2v ", mat.data[row*mat.size+col])
    //         // fmt.printf("%v ", mat.data[row*mat.size+col])
    //     }
    //     fmt.printfln("* %v = %v", mat.label_ids[row], mat.rhs_vector[row])
    // }

    // x, y := get_location("SHOVEL", locs)
    // fmt.printfln("Part 1: %v,%v", x, y)
}

// @(test)
// day7_example_part1 :: proc(t: ^testing.T) {
//     input := """
//     A is at 10606,13707
//     B is +17,-161 from A
//     C is -91,+60 from D
//     E is at 10379,13888
//     G is +0,-0 from H
//     SHOVEL is between F and C
//     F is at 9960,13817
//     D is between E and B
//     """
//
//     locs := parse_locations(input)
//     defer {
//         for k, v in locs {
//             delete(k)
//             delete(v.from)
//             delete(v.to)
//         }
//         delete(locs)
//     }
//
//     x, y := get_location("SHOVEL", locs)
//     testing.expect_value(t, x, 10185)
//     testing.expect_value(t, y, 13797)
// }
