package aoc

import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"

Tile :: enum(u8) {
    Tree,
    Ground,
}

Map :: struct {
    tiles: [dynamic]Tile,
    width: int,
    height: int,
}

map_make :: proc(input: string) -> Map {
    trimmed := strings.trim_space(input)
    lines := strings.split_lines(trimmed, context.temp_allocator)
    width := len(lines[0])
    height := len(lines)

    tiles := make([dynamic]Tile, width*height)

    for line, y in lines {
        ensure(len(line) == width)
        for c, x in line {
            switch c {
            case '.': tiles[x+y*width] = Tile.Ground
            case '#': tiles[x+y*width] = Tile.Tree
            }
        }
    }

    return Map {
        tiles = tiles,
        width = width,
        height = height,
    }
}

map_delete :: proc(m: Map) {
    delete(m.tiles)
}

map_get_tile :: proc(m: Map, x, y: int) -> Tile {
    if x < 0 || x >= m.width || y < 0 || y >= m.height {
        return Tile.Ground
    }
    return m.tiles[x + y*m.width]
}

map_is_rotated_square :: proc(m: Map, x, y: int, length, rotation: int) -> bool {
    return map_get_tile(m, x, y) == Tile.Tree &&
    // Top right
    map_get_tile(m, x + length - rotation, y + rotation) == Tile.Tree &&
    // Bottom right
    map_get_tile(m, x + length - rotation*2, y + length) == Tile.Tree &&
    // Bottom left
    map_get_tile(m, x - rotation, y + length - rotation) == Tile.Tree
}

map_count_rotated_squares :: proc(m: Map) -> int {
    count := 0

    for y in 0..<m.width-1 {
        for x in 0..<m.width-1 {
            if map_get_tile(m, x, y) == Tile.Ground {
                continue
            }

            // NOTE: There's a better way of finding the bounds of the length
            // as to not do a bunch of unnecessary checks. I can't be bothered
            // figuring that out right now though.
            left_edge_distance := x
            right_edge_distance := m.width - x
            bottom_edge_distance := m.height - y
            for length in 1..<max(left_edge_distance, right_edge_distance, bottom_edge_distance) {
                for rotation in 0..<length {
                    if map_is_rotated_square(m, x, y, length, rotation) {
                        count += 1
                    }
                }
            }
        }
    }

    return count
}

main :: proc() {
    tracker: mem.Tracking_Allocator
    mem.tracking_allocator_init(&tracker, context.allocator)
    defer mem.tracking_allocator_destroy(&tracker)
    context.allocator = mem.tracking_allocator(&tracker)
    defer {
        for _, leak in tracker.allocation_map {
            fmt.printf("%v leaked %m\n", leak.location, leak.size)
        }
    }

    data := os.read_entire_file("day3-input.txt", context.allocator) or_else os.exit(1)
    defer delete(data)
    input := string(data)
    input = strings.trim_space(input)

    forest := map_make(input)
    defer map_delete(forest)

    fmt.printfln("Part 2: %v", map_count_rotated_squares(forest))
}

@(test)
test_square_checker :: proc(t: ^testing.T) {
    {
        m := map_make("""
            #...#
            .....
            .....
            .....
            #...#
            """)
        defer map_delete(m)
        testing.expect_value(t, map_is_rotated_square(m, 0, 0, 4, 0), true)
    }

    {
        m := map_make("""
            .#...
            ....#
            .....
            #....
            ...#.
            """)
        defer map_delete(m)
        testing.expect_value(t, map_is_rotated_square(m, 1, 0, 4, 1), true)
    }

    {
        m := map_make("""
            ..#..
            .....
            #...#
            .....
            ..#..
            """)
        defer map_delete(m)
        testing.expect_value(t, map_is_rotated_square(m, 2, 0, 4, 2), true)
    }

    {
        m := map_make("""
            ....#..
            .......
            #......
            .......
            ......#
            .......
            ..#....
            """)
        defer map_delete(m)
        testing.expect_value(t, map_is_rotated_square(m, 4, 0, 6, 4), true)
    }
}

@(test)
test_square_counter_one :: proc(t: ^testing.T) {
    maps := []string {
        """
        #...#
        .....
        .....
        .....
        #...#
        """,

        """
        .#...
        ....#
        .....
        #....
        ...#.
        """,

        """
        ..#..
        .....
        #...#
        .....
        ..#..
        """,

        """
        ....#..
        .......
        #......
        .......
        ......#
        .......
        ..#....
        """
    }


    for input in maps {
        m := map_make(input)
        defer map_delete(m)
        testing.expect_value(t, map_count_rotated_squares(m), 1)
    }
}

@(test)
test_square_counter_six :: proc(t: ^testing.T) {
    maps := []string {
        """
        #..#..#
        .......
        .......
        #..#..#
        .......
        .......
        #..#..#
        """,

        """
        ..#....
        ....#..
        .#....#
        ...#...
        #....#.
        ..#....
        ....#..
        """
    }


    for input in maps {
        m := map_make(input)
        defer map_delete(m)
        testing.expect_value(t, map_count_rotated_squares(m), 6)
    }
}

@(test)
test_square_counter_jumble :: proc(t: ^testing.T) {
    m := map_make("""
        #.###
        .##.#
        ##.##
        .#.#.
        .##.#
        """)
    defer map_delete(m)
    testing.expect_value(t, map_count_rotated_squares(m), 5)
}

@(test)
test_square_counter_full_grid :: proc(t: ^testing.T) {
    m := map_make("""
        #######
        #######
        #######
        #######
        #######
        #######
        #######
        """)
    defer map_delete(m)
    testing.expect_value(t, map_count_rotated_squares(m), 196)
}
