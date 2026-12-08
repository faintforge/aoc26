package aoc26

import "core:fmt"
import "core:strings"

main :: proc() {
    seed := "nhvfdcbj"
    password_start := 1241
    password_length := 16

    // seed := "abcde"
    // password_start := 60
    // password_length := 8

    sb := strings.builder_make()
    strings.write_string(&sb, seed)
    for i := 0; strings.builder_len(sb) < password_start+password_length; i += 1 {
        #reverse for b in sb.buf[i:][:i+1] {
            strings.write_byte(&sb, b)
        }
        // fmt.println(i, strings.to_string(sb))
    }

    result := strings.to_string(sb)
    fmt.println(result[password_start-1:][:password_length])
}
