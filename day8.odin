package aoc26

import "core:fmt"
import "core:math"
import "core:strings"

tri_num :: proc(n: int) -> int {
    return n*(n+1)/2
}

tri_num_inv :: proc(x: int) -> f64 {
    // x = n*(n+1)/2
    // x = (n^2+n)/2
    // 2x = n^2+n
    // n^2+n-2x = 0
    // n = -1/2+sqrt(1/4+2x)
    return -1.0/2.0 + math.sqrt(1.0 / 4.0 + 2.0*f64(x))
}

get_letter_from_seq :: proc(seed: string, index: int) -> u8 {
    if index < len(seed) {
        return seed[index]
    }

    seed_offset := index - len(seed)

    // Number of elements in this part of the sequence and the starting index
    // of the sequence.
    tri_n := int(math.floor(tri_num_inv(seed_offset))) + 1
    first_num_of_seq := tri_num(tri_n-1)
    seq_offset := first_num_of_seq - seed_offset + tri_n - 1
    next_index := tri_n + seq_offset - 1

    return get_letter_from_seq(seed, next_index)
}

naive_build_seq :: proc(seed: string, length: int) -> string {
    sb := strings.builder_make_len_cap(0, length)
    strings.write_string(&sb, seed)
    for i := 0;; i += 1 {
        for j := i; j >= 0; j -= 1 {
            strings.write_byte(&sb, sb.buf[i+j])
            if strings.builder_len(sb) == length {
                return strings.to_string(sb)
            }
        }

    }
}

main :: proc() {
    /*
       MATH
       seq[0..<N] = seed[n] where N = len(seed)

       seq[N+0] = seq[0]

       seq[N+1] = seq[2]
       seq[N+2] = seq[1]

       seq[N+3] = seq[5]
       seq[N+4] = seq[4]
       seq[N+5] = seq[3]

       seq[N+6] = seq[9]
       seq[N+7] = seq[8]
       seq[N+8] = seq[7]
       seq[N+9] = seq[6]

       seq[N+10] = seq[14]
       seq[N+11] = seq[13]
       seq[N+12] = seq[12]
       seq[N+13] = seq[11]
       seq[N+14] = seq[10]

       seq[N+15] = seq[20]
       seq[N+16] = seq[19]
       seq[N+17] = seq[18]
       seq[N+18] = seq[17]
       seq[N+19] = seq[16]
       seq[N+20] = seq[15]

       The starting number of each is just one number in the triangular number
       series. Finding the triangular number above and below n should give us
       enough to recursively walk backwards until we have an index into seed.

       NOTE
       Holy shit. After like 3 hours I finally found the problem. My solution
       was correct but the thing that messed it up was floating point accuracy.
       Using f32 instead of a f64 gave the wrong answer when the starting index
       was big. I'll never use f32 again in these puzzle solving things :(
     */

    seed := "nhvfdcbj"
    password_start := 1241
    password_length := 16

    // seed := "abcde"
    // password_start := 60
    // password_length := 8

    answer := make([]u8, password_length)
    defer delete(answer)
    for i in 0..<password_length {
        answer[i] = get_letter_from_seq(seed, password_start+i-1)
    }
    fmt.printfln("Part 1: %v", string(answer))

    for i in 0..<password_length {
        answer[i] = get_letter_from_seq(seed, 100000000000000 + password_start+i-1)
    }
    fmt.printfln("Part 2: %v", string(answer))
}
