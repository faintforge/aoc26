package aoc26

import "core:testing"
import "core:fmt"
import "core:math"
import "core:os"
import "core:strconv"
import "core:strings"

/*
   THOUGHTS
   The middle light will always, assuming the grid has a single middle, have
   the most connections with 4 neighbors. It's specified to be a *square* grid.
 */

Node :: distinct [dynamic; 4]int

node_intersection :: proc(lhs, rhs: Node, allocator := context.allocator) -> []int {
    min_len := min(len(lhs), len(rhs))
    result := make([dynamic]int, 0, min_len, allocator)
    for i in 0..<min_len {
        if lhs[i] == rhs[i] {
            append(&result, lhs[i])
        }
    }
    return result[:]
}

node_remove :: proc(node: ^Node, num: int) -> bool {
    for n, i  in node {
        if n == num {
            ordered_remove(node, i)
            return true
        }
    }
    return false
}

node_is_subset :: proc(node: Node, set: []int) -> bool {
    if len(set) > len(node) {
        return false
    }

    outer: for a in set {
        for b in node {
            if a == b {
                continue outer
            }
        }
        return false
    }

    return true
}

parse_lights :: proc(input: string, allocator := context.allocator) -> map[int]Node {
    result := make(map[int]Node, allocator)

    it := strings.trim_space(input)
    for line in strings.split_lines_iterator(&it) {
        delim := strings.index_byte(line, '-')
        num, num_ok := strconv.parse_int(line[:delim])
        assert(num_ok)
        if !(num in result) {
            result[num] = {}
        }

        neighbors := line[delim+1:]
        for neighbor_str in strings.split_by_byte_iterator(&neighbors, ',') {
            neighbor_num, neighbor_ok := strconv.parse_int(neighbor_str)
            assert(neighbor_ok)
            if !(neighbor_num in result) {
                result[neighbor_num] = {}
            }

            append(&result[num], neighbor_num)
            append(&result[neighbor_num], num)
        }
    }

    return result
}

construct_matrix :: proc(light_map: map[int]Node) -> (mat: []int, side_len: int) {
    side_len = int(math.sqrt(f64(len(light_map))))
    mat = make([]int, len(light_map))

    first_corner := max(int)
    for k, v in light_map {
        if len(v) == 2 {
            // Find the smallest one because iteration order of map isn't
            // deterministic making debugging harder.
            if k < first_corner {
                first_corner = k
            }
        }
    }

    // First fill in the first row and column so we can query those to fill in
    // the rest of the grid.
    mat[0] = first_corner

    {
        last := &light_map[first_corner]
        last_num := first_corner
        outer_row: for x in 1..<side_len {
            for neighbor_num, i in last {
                neighbors := &light_map[neighbor_num]
                if len(neighbors) <= 3 {
                    ordered_remove(last, i)
                    node_remove(neighbors, last_num)
                    mat[x] = neighbor_num
                    last = neighbors
                    last_num = neighbor_num
                    continue outer_row
                }
            }
        }
    }

    {
        last := &light_map[first_corner]
        last_num := first_corner
        outer_col: for y in 1..<side_len {
            for neighbor_num, i in last {
                neighbors := &light_map[neighbor_num]
                if len(neighbors) <= 3 {
                    ordered_remove(last, i)
                    node_remove(neighbors, last_num)
                    mat[y*side_len] = neighbor_num
                    last = neighbors
                    last_num = neighbor_num
                    continue outer_col
                }
            }
        }
    }

    {
        for y in 1..<side_len {
            last_num := mat[y*side_len]
            last := &light_map[last_num]
            for x in 1..<side_len {
                neighbor_set := []int {
                    mat[x+(y-1)*side_len],
                    mat[x-1+y*side_len],
                }

                for neighbor_num, i in last {
                    neighbors := &light_map[neighbor_num]
                    if node_is_subset(neighbors^, neighbor_set) {
                        ordered_remove(last, i)
                        node_remove(neighbors, last_num)
                        mat[x+y*side_len] = neighbor_num
                        last = neighbors
                        last_num = neighbor_num
                        break
                    }
                }
            }
        }
    }

    return mat, side_len
}

Vec2_Cart :: struct { x, y: int }
Vec2_Polar :: struct { theta, length: f32 }

vec2_cart_sub :: proc(lhs, rhs: Vec2_Cart) -> Vec2_Cart {
    return {lhs.x - rhs.x, lhs.y-rhs.y}
}

vec2_cart_to_polar :: proc(vec: Vec2_Cart) -> Vec2_Polar {
    return {
        theta = math.atan2(f32(vec.y), f32(vec.x)),
        length = math.sqrt(f32(vec.x*vec.x + vec.y*vec.y)),
    }
}

vec2_polar_to_cart :: proc(vec: Vec2_Polar) -> Vec2_Cart {
    return {
        x=int(math.cos(vec.theta)*vec.length),
        y=int(math.sin(vec.theta)*vec.length),
    }
}

Coord :: struct {
    num: int,
    using pos: Vec2_Cart,
}

find_2026_coords :: proc(mat: []int, side_len: int, known_coords: []Coord) -> Vec2_Cart {
    /*
       THOUGHTS
       It seems as though the given coordinates are scaled. Given that they are
       if I find the manhattan distance between the given numbers in my matrix
       and the given coordinates, I should get that scaling factor and can then
       check for rotation.

       UPDATE
       Turns out it's not scaled, it's offset. My first instinct is to check
       where the index is in relation to the bounds of the matrix and kind of
       apply that offset to the given coordinates somehow.

       Since we have three numbers we can form two triangle, one from the given
       coords and one based on the matrix. The two should be congruent which
       means we can find the rotation and then the offset.

       Using polar coordinates to compare angles between the two triangles
       should give us what we're looking for.
     */

    assert(len(known_coords) == 3)

    t0 := known_coords
    t1: [3]Coord
    for given, i in known_coords {
        idx: int
        for n, j in mat {
            if n == given.num {
                idx = j
                break
            }
        }
        y, x := math.divmod(idx, side_len)
        t1[i] = Coord {
            num=given.num,
            x=x,
            y=y,
        }
    }

    t0_sides := [3]Vec2_Polar {
        vec2_cart_to_polar(vec2_cart_sub(t0[0].pos, t0[1].pos)),
        vec2_cart_to_polar(vec2_cart_sub(t0[1].pos, t0[2].pos)),
        vec2_cart_to_polar(vec2_cart_sub(t0[2].pos, t0[0].pos)),
    }
    t1_sides := [3]Vec2_Polar {
        vec2_cart_to_polar(vec2_cart_sub(t1[0].pos, t1[1].pos)),
        vec2_cart_to_polar(vec2_cart_sub(t1[1].pos, t1[2].pos)),
        vec2_cart_to_polar(vec2_cart_sub(t1[2].pos, t1[0].pos)),
    }

    delta_theta := [3]f32 {
        t1_sides[0].theta - t0_sides[0].theta,
        t1_sides[1].theta - t0_sides[1].theta,
        t1_sides[2].theta - t0_sides[2].theta,
    }
    // I know this is absolutely terrible design, hardcoding stuff like this is
    // just disgusting, but I'm really tired and just want this to be over.
    for i := 0; i < len(delta_theta)-1; i += 1 {
        fmt.assertf(abs(delta_theta[i] - delta_theta[i+1]) < 1e-6, "It's supposed to be one clock-wise rotation.")
    }

    half_len := f32(side_len) / 2.0
    for &coord in t1 {
        xf := f32(coord.x) - half_len
        yf := f32(coord.y) - half_len
        xf, yf = -yf, xf
        xf += half_len
        yf += half_len
        coord.x = int(xf)
        coord.y = int(yf)
    }

    offset := Vec2_Cart {-1, -1}
    for i in 0..<3 {
        if offset == {-1,-1} {
            offset = {
                x=t0[i].x - t1[i].x,
                y=t0[i].y - t1[i].y
            }
        }
        assert(offset == {
                x=t0[i].x - t1[i].x,
                y=t0[i].y - t1[i].y
        })
    }

    index2026: int
    for n, i in mat {
        if n == 2026 {
            index2026 = i
            break
        }
    }
    y, x := math.divmod(index2026, side_len)
    {
        xf := f32(x) - half_len
        yf := f32(y) - half_len
        xf, yf = -yf, xf
        xf += half_len
        yf += half_len
        return {int(xf) + offset.x, int(yf) + offset.y}
    }
}

main :: proc() {
    input_raw, err := os.read_entire_file("day6-input.txt", context.allocator)
    assert(err == nil)
    defer delete(input_raw)
    input := string(input_raw)

    light_map := parse_lights(input)
    defer delete(light_map)

    mat, side_len := construct_matrix(light_map)
    defer delete(mat)

    middle := side_len/2
    fmt.printfln("Part 1: %v", mat[middle+middle*side_len])

    coords := find_2026_coords(mat, side_len, []Coord {
        {1,{47,30}},
        {2,{29,59}},
        {3,{56,35}},
    })
    fmt.printfln("Part 2: %v,%v", coords.x, coords.y)
}

@(test)
subset :: proc(t: ^testing.T) {
    testing.expect(t, node_is_subset(Node{1,2,3,4}, []int{2,4}))
    testing.expect(t, node_is_subset(Node{1,2,3,4}, []int{1,4,3}))
    testing.expect(t, node_is_subset(Node{1,2,3,4}, []int{1,4,3,2}))
    testing.expect(t, node_is_subset(Node{1,2,3,4}, []int{4,3,2,1}))
    testing.expect(t, !node_is_subset(Node{1,3,4}, []int{4,3,2,1}))
    testing.expect(t, node_is_subset(Node{1,3,4}, []int{1}))
    testing.expect(t, !node_is_subset(Node{1,3,4}, []int{1,2,8}))
}

@(test)
day6_example_part1 :: proc(t: ^testing.T) {
    input := """
    7-8
    6-9,8
    1-4,6
    5-7,6,2
    9-2,4
    3-1
    8-3
    """

    light_map := parse_lights(input)
    defer delete(light_map)

    mat, side_len := construct_matrix(light_map)
    defer delete(mat)

    middle := side_len/2
    testing.expect_value(t, mat[middle+middle*side_len], 6)
}
