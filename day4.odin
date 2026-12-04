package aoc26

import "base:runtime"
import "core:fmt"
import "core:log"
import "core:mem"
import "core:os"
import "core:slice"
import "core:strings"
import "core:testing"

/*
   rgbrgbrgbr -> rgb
   ?rv -> vr
   o??v???y -> o.yv.
   ??bg?v?? -> .vbg
   ??b????? -> b
   ??? -> .

   ALGORITHM IDEA
   Backtracking. Create a pool of possible color choices, produce a sequence
   of the lower-bound length (number of colors that appear in the puzzle) and
   check if it satisfies the puzzle constraints. If not, change the last color
   in the sequence until all options are exhausted, then go to the second last
   and so on. If no solution of lower-bound length is found, add one to the
   sequence length and repeat.
 */

color_pool_create :: proc(barcode: string, allocator := context.allocator) -> []u8 {
    runtime.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    unique := make(map[u8]struct{}, context.temp_allocator)
    for c in barcode {
        if c == '?' {
            continue
        }
        unique[u8(c)] = {}
    }

    pool := make([]u8, len(unique), allocator)
    i := 0
    for k, _ in unique {
        pool[i] = k
        i += 1
    }
    slice.sort(pool)
    return pool
}

does_sequence_satisfy_constraints :: proc(barcode: string, sequence: string) -> bool {
    for c, i in barcode {
        if c == '?' {
            continue
        }

        if u8(c) != sequence[i % len(sequence)] {
            return false
        }
    }

    return true;
}

find_shortest_sequence :: proc(barcode: string) -> string {
    pool := color_pool_create(barcode)
    defer delete(pool)

    log.debugf("Color pool: %v", string(pool))

    lower_bound := len(pool)
    upper_bound := len(barcode)
    if lower_bound == 0 {
        data := make([]u8, 1)
        data[0] = '.'
        return string(data)
    }

    // ?rv
    // 1. rr
    // 2. rv
    // 3. vr - done

    buf := make([dynamic]u8, lower_bound)
    for i in 0..<lower_bound {
        buf[i] = pool[0]
    }

    checked_count := 0
    for len(buf) <= upper_bound {
        seq := string(buf[:])
        if does_sequence_satisfy_constraints(barcode, seq) {
            return seq
        }

        checked_count += 1
        if checked_count % 1000000 == 0 {
            log.infof("Checked %v sequences", checked_count)
        }

        outer: for i := len(buf)-1; i >= 0; i -= 1 {
            if buf[i] == pool[len(pool)-1] {
                if i == 0 {
                    append(&buf, pool[0])
                }
                buf[i] = pool[0]
                continue
            }

            for c, j in pool {
                if c == buf[i] {
                    buf[i] = pool[j+1]
                    break outer
                }
            }
        }
    }

    // log.debug("Shits fucked")
    // log.debugf("Barcode: %v", barcode)
    return "Shits fucked yo"
}

construct_barcode :: proc(barcode: string, sequence: string, allocator := context.allocator) -> string {
    data := make([]u8, len(barcode), allocator=allocator)
    for i in 0..<len(barcode) {
        data[i] = sequence[i % len(sequence)]
    }
    return string(data)
}

do_barcodes_match :: proc(mangled: string, constructed: string) -> bool {
    if len(mangled) != len(constructed) {
        return false
    }

    for c, i in mangled {
        if c != '?' && constructed[i] != u8(c) {
            return false
        }
    }

    return true
}

part1 :: proc() {
    content, _ := os.read_entire_file("day4-input.txt", context.allocator)
    defer delete(content)
    accum := 0
    input := string(content)
    for barcode in strings.split_lines_iterator(&input) {
        seq := find_shortest_sequence(barcode)
        accum += len(seq)
        // fmt.println(seq)
        delete(seq)
    }
    fmt.printfln("Part 1: %v", accum)
}

find_lower_bound :: proc(barcode: string) -> int {
    log.debugf("Barcode: %v", barcode)
    outer: for period in 1..=len(barcode) {
        log.debugf("Checking period %v", period)
        for offset in 0..<period {
            // if offset+period >= len(barcode) {
            //     break
            // }

            needed_color: u8 = '?'
            for i := 0; i < len(barcode); i += period {
                if i+offset+period >= len(barcode) {
                    break
                }

                curr := barcode[i+offset]
                if curr != '?' {
                    needed_color = curr
                }

                next := barcode[i+offset+period]
                if needed_color != '?' && next != '?' && next != needed_color {
                    continue outer
                }
            }
        }
        return period
    }

    unreachable()
}

part1_fast :: proc() {
    content, _ := os.read_entire_file("day4-input.txt", context.allocator)
    defer delete(content)
    accum := 0
    input := string(content)
    for barcode in strings.split_lines_iterator(&input) {
        accum += find_lower_bound(barcode)
    }
    fmt.printfln("Part 1: %v", accum)
}

part2 :: proc() {
    content, _ := os.read_entire_file("day4-input.txt", context.allocator)
    barcode, _ := strings.remove_all(string(content), "\n")
    delete(content)

    accum := 0
    length := find_lower_bound(barcode)
    fmt.printfln("Part 2: %v", length)

    delete(barcode)
}

main :: proc() {
    context.logger = log.create_console_logger(lowest=.Warning)

    tracker: mem.Tracking_Allocator
    mem.tracking_allocator_init(&tracker, context.allocator)
    defer mem.tracking_allocator_destroy(&tracker)
    context.allocator = mem.tracking_allocator(&tracker)
    defer {
        for _, leak in tracker.allocation_map {
            fmt.printf("%v leaked %m\n", leak.location, leak.size)
        }
    }

    part1()
    // part1_fast()
    part2()

    // length := find_lower_bound("rro???g?g?????r???????g???yy?v?o???vb?g???y??v?or????r?o????????r??v?r")
    // length := find_lower_bound("o??v???y")
    // fmt.println(length)
}

@(test)
correct_seq :: proc(t: ^testing.T) {
    Input :: struct {
        barcode: string,
        min_seq_len: int,
    }

    barcodes := [?]Input {
        {"rgbrgbrgbr", 3},
        {"?rv", 2},
        {"o??v???y", 5},
        {"??bg?v??", 4},
        {"??b?????", 1},
        {"???", 1},
    }

    for input in barcodes {
        seq := find_shortest_sequence(input.barcode)
        defer delete(seq)
        constructed := construct_barcode(input.barcode, seq)
        defer delete(constructed)
        testing.expectf(t, do_barcodes_match(input.barcode, constructed), "expected match: %v, %v", input.barcode, constructed)
        testing.expect_value(t, len(seq), input.min_seq_len)
    }
}

@(test)
correct_sum :: proc(t: ^testing.T) {
    barcodes := [?]string {
        "rgbrgbrgbr",
        "?rv",
        "o??v???y",
        "??bg?v??",
        "??b?????",
        "???",
    }

    accum := 0
    for barcode in barcodes {
        seq := find_shortest_sequence(barcode)
        accum += len(seq)
        delete(seq)
    }
    testing.expect_value(t, accum, 16)
}

@(test)
lower_bound :: proc(t: ^testing.T) {
    Input :: struct {
        barcode: string,
        min_seq_len: int,
    }

    barcodes := [?]Input {
        {"rgbrgbrgbr", 3},
        {"?rv", 2},
        {"o??v???y", 5},
        {"??bg?v??", 4},
        {"??b?????", 1},
        {"???", 1},
    }

    accum := 0
    for input in barcodes {
        length := find_lower_bound(input.barcode)
        testing.expect_value(t, length, input.min_seq_len)
        accum += length
    }
    testing.expect_value(t, accum, 16)

    length := find_lower_bound("rro???g?g?????r???????g???yy?v?o???vb?g???y??v?or????r?o????????r??v?r")
    testing.expect_value(t, length, 16)
}
