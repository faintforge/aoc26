package main

import "core:fmt"
import "core:os"
import "core:sort"
import "core:strconv"
import "core:strings"

Entry :: struct {
    key: int,
    value: int,
}

main :: proc() {
    // data, err := os.read_entire_file("day1-input-example.txt", context.allocator)
    data, err := os.read_entire_file("day1-input.txt", context.allocator)
    if err != nil {
        os.exit(1)
    }
    defer delete(data, context.allocator)

    id_map := make(map[int]int)
    defer delete(id_map)

    it := string(data)
    for line in strings.split_lines_iterator(&it) {
        val, err := strconv.parse_int(line, 10)
        if err != true {
            os.exit(1)
        }
        id_map[val] += 1
    }

    entries := make([dynamic]Entry)
    defer delete(entries)
    for key, value in id_map {
        append(&entries, Entry{key, value})
    }
    assert(len(entries) >= 3)
    sort.quick_sort_proc(entries[:], proc(a, b: Entry) -> int {
        return b.value - a.value
    })

    part1 := 1
    part2 := 1
    for i in 0..<3 {
        part1 *= entries[i].key
        part2 *= entries[len(entries) - i - 1].key
    }

    fmt.printfln("Part 1: %v", part1)
    fmt.printfln("Part 2: %v", part2)
}
