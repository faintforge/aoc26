package aoc

import "core:fmt"
import "core:os"
import "core:strings"

Waypoint :: enum {
    Red,
    Orange,
    Yellow,
    Green,
    Blue,
    Violet,
}

rune_to_waypoint :: proc(c: rune) -> Waypoint {
    switch c {
    case 'r': return Waypoint.Red
    case 'o': return Waypoint.Orange
    case 'y': return Waypoint.Yellow
    case 'g': return Waypoint.Green
    case 'b': return Waypoint.Blue
    case 'v': return Waypoint.Violet
    case:
        fmt.printfln("Invalid waypoint: '%v' (%v)", c, cast(int) c)
        unreachable()
    }
}

waypoint_to_rune :: proc(w: Waypoint) -> rune {
    switch w {
    case Waypoint.Red:    return 'r'
    case Waypoint.Orange: return 'o'
    case Waypoint.Yellow: return 'y'
    case Waypoint.Green:  return 'g'
    case Waypoint.Blue:   return 'b'
    case Waypoint.Violet: return 'v'
    case: unreachable()
    }
}

robot :: proc(program: string) -> int {
    pos := Waypoint.Red
    distance := 0
    for inst in program {
        dest := rune_to_waypoint(inst)

        diff := cast(int) (dest - pos)
        if diff == 0 {
        }
        if diff <= 0 {
            diff += len(Waypoint)
        }
        distance += diff
        pos = dest
    }
    return distance
}

longest_program :: proc(program: string) -> string {
    waypoints := make(map[Waypoint]int)
    defer delete(waypoints)

    for w in program {
        waypoints[rune_to_waypoint(w)] += 1
    }

    pos := 0
    builder := strings.builder_make()
    for i := len(Waypoint); i > 0; i -= 1 {
        idx := i % len(Waypoint)
        for _ in 0..<waypoints[cast(Waypoint) idx] {
            strings.write_rune(&builder, waypoint_to_rune(cast(Waypoint) idx))
        }
    }
    return strings.to_string(builder)
}

main :: proc() {
    data := os.read_entire_file("day2-input.txt", context.allocator) or_else os.exit(1)
    defer delete(data)
    program := string(data)
    program = strings.trim_space(program)

    long_program := longest_program(program)
    defer delete(long_program)

    fmt.printfln("Part 1: %v", robot(program))
    fmt.printfln("Part 2: %v", robot(long_program))
}
