package aoc26

import "base:runtime"
import "core:fmt"
import "core:log"
import "core:mem"
import "core:os"
import "core:strconv"
import "core:strings"
import "core:testing"

Location_Type :: enum {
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

parse_locations :: proc(input: string, allocator := context.allocator) -> map[string]Location {
    locs := make(map[string]Location, allocator)

    it := strings.trim_space(input)
    for line in strings.split_lines_iterator(&it) {
        runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

        parts := strings.split(line, " ", context.temp_allocator)

        label := parts[0]
        assert(parts[1] == "is")

        if label in locs {
            log.debugf("Duplicate label %v. Ignoring both.", label)
            k, v := delete_key(&locs, label)
            delete(k)
            delete(v.from)
            delete(v.to)
        }

        switch parts[2] {
        case "between":
            assert(len(parts) == 6)
            assert(parts[4] == "and")
            from := parts[3]
            to := parts[5]
            locs[strings.clone(label, allocator)] = {
                type = .Between,
                x = 0,
                y = 0,
                from = strings.clone(from, allocator),
                to = strings.clone(to, allocator),
                is_known = false,
            }
        case "at":
            assert(len(parts) == 4)
            x, y := parse_coords(parts[3])
            locs[strings.clone(label, allocator)] = {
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
            anchor := parts[4]
            x, y := parse_coords(parts[2])
            locs[strings.clone(label, allocator)] = {
                type = .Offset,
                x = x,
                y = y,
                from = strings.clone(anchor, allocator),
                to = "",
                is_known = false,
            }
        }
    }

    return locs
}

get_location :: proc(label: string, locs: map[string]Location) -> (x, y: int) {
    loc, ok := locs[label]
    fmt.ensuref(ok, "%v is not a valid location label", label)

    switch loc.type {
    case .Between:
        x0, y0 := get_location(loc.from, locs)
        x1, y1 := get_location(loc.to, locs)
        loc.x = x0 + (x1 - x0) / 2
        loc.y = y0 + (y1 - y0) / 2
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

    input_raw, err := os.read_entire_file("day7-input.txt", context.allocator)
    assert(err == nil)
    defer delete(input_raw)
    input := string(input_raw)

    locs := parse_locations(input)
    defer {
        for k, v in locs {
            delete(k)
            delete(v.from)
            delete(v.to)
        }
        delete(locs)
    }

    x, y := get_location("SHOVEL", locs)
    fmt.printfln("Part 1: %v,%v", x, y)
}

@(test)
day7_example_part1 :: proc(t: ^testing.T) {
    input := """
    A is at 10606,13707
    B is +17,-161 from A
    C is -91,+60 from D
    E is at 10379,13888
    G is +0,-0 from H
    SHOVEL is between F and C
    F is at 9960,13817
    D is between E and B
    """

    locs := parse_locations(input)
    defer {
        for k, v in locs {
            delete(k)
            delete(v.from)
            delete(v.to)
        }
        delete(locs)
    }

    x, y := get_location("SHOVEL", locs)
    testing.expect_value(t, x, 10185)
    testing.expect_value(t, y, 13797)
}
