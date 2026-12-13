package aoc26

import "core:log"
import "core:math"
import "base:runtime"
import "core:fmt"
import "core:os"
import "core:strings"

Vec2 :: distinct [2]int

Room :: struct {
    start: Vec2,
    goal: Vec2,
}

Cell :: enum u8 {
    Path,
    Wall,
}

Region :: struct {
    size: Vec2,
    grid: []Cell,
    rooms: []Room,
}

parse_input :: proc(input: string) -> []Region {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    regions_str := strings.split(strings.trim_space(input), "\n\n", context.temp_allocator)
    regions := make([]Region, len(regions_str))

    for region, i in regions_str {
        size := Vec2{strings.index_byte(region, '\n'), strings.count(region, "\n")+1}

        grid := make([]Cell, size.x*size.y)
        rooms := make([]Room, strings.count(region, "@"))

        it := region
        y := 0
        robot_count := 0
        shelter_count := 0
        for line in strings.split_lines_iterator(&it) {
            for c, x in line {
                cell: Cell
                switch c {
                case '.': cell = .Path
                case '#': cell = .Wall
                case '@':
                    rooms[robot_count].start = {x,y}
                    robot_count += 1
                    cell = .Path
                case 'S':
                    rooms[shelter_count].goal = {x,y}
                    shelter_count += 1
                    cell = .Path // Shelter
                case: panic("invalid input")
                }
                grid[x+y*size.x] = cell
            }
            y += 1
        }

        regions[i] = {
            size = size,
            grid = grid,
            rooms = rooms,
        }
    }

    return regions
}

// Taxicab distance
distance :: proc(a, b: Vec2) -> int {
    diff := b - a
    return abs(diff.x)+abs(diff.y)
}

room_shortest_path :: proc(room: Room, grid: []Cell, size: Vec2) -> int {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    // https://en.wikipedia.org/wiki/A*_search_algorithm
    open_set := make(map[Vec2]int, context.temp_allocator)
    closed_set := make(map[Vec2]Vec2, context.temp_allocator)

    open_set[room.start] = distance(room.start, room.start) + distance(room.start, room.goal)

    for len(open_set) > 0 {
        best_candidate: Vec2
        best_score := max(int)
        for pos, score in open_set {
            if score < best_score {
                best_score = score
                best_candidate = pos
            }
        }

        curr := best_candidate
        delete_key(&open_set, curr)

        if curr == room.goal {
            steps_taken := 0
            pos := curr
            for pos != room.start {
                pos = closed_set[pos]
                steps_taken += 1
            }

            return steps_taken
        }

        for dir in ([]Vec2{{0,-1},{0,1},{-1,0},{1,0}}) {
            pos := curr+dir
            neighbor := grid[pos.x+pos.y*size.x]
            if neighbor == .Path && pos not_in closed_set {
                open_set[pos] = distance(pos, room.start) + distance(pos, room.goal)
                closed_set[pos] = curr
            }
        }

        // log.debugf("visiting %v: %v", curr, best_score)
    }

    log.error("could not reach goal")
    return -1
}

region_shortest_paths :: proc(region: Region) -> int {
    sum := 0
    for room in region.rooms {
        length := room_shortest_path(room, region.grid, region.size)
        sum += length
    }
    return sum
}

main :: proc() {
    when ODIN_DEBUG {
        context.logger = log.create_console_logger()
    }

    // input := """
    // ###################
    // #@#...#@....#@....#
    // #.#.#.#.###.#.#####
    // #...#.#.#.#.#.#...#
    // #.#####.#.#.#.#.#.#
    // #....S#...#S#...#S#
    // ###################
    //
    // #########################
    // #@..#.#@....#@..#.#@....#
    // #.###.#.#####.#.#.#####.#
    // #.....#.#...#.#.#.#.#...#
    // #####.#.#.###.###.#.#.###
    // #....S#....S#....S#....S#
    // #########################
    //
    // #########################
    // #@..#...#@....#.#@......#
    // #.#.#.#.#.#####.#.#.#####
    // #.#...#.#.#.....#.#.....#
    // #.#######.#.###.#.#####.#
    // #...#...#.#...#.#.#...#.#
    // #.#.#.###.###.#.#.###.#.#
    // #.#....S#.....#S#...#..S#
    // #########################
    // """
    // _ = ""

    input_raw, err := os.read_entire_file("day10-input.txt", context.allocator)
    assert(err == nil)
    defer delete(input_raw)
    input := string(input_raw)

    regions := parse_input(input)
    defer delete(regions)

    // region_shortest_paths(regions[0])
    // fmt.println(room_shortest_path(regions[0].rooms[0], regions[0].grid, regions[0].size))

    accum := 1
    for region in regions {
        accum *= region_shortest_paths(region)
    }
    fmt.printfln("Part 1: %v", accum)
}
