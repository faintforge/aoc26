const std = @import("std");
const expectEqual = std.testing.expectEqual;

// Algorithm:
// Scan from left to right, top to bottom. If a tree is found, continue scanning
// the row for another tree. If one is found, iterate down the columns of the
// trees and see if two more are found at the same row. That determines if we
// have a square of trees or not.

const Tile = enum(u1) {
    Ground,
    Tree
};

const Map = struct {
    allocator: std.mem.Allocator,
    tiles: []Tile,
    width: usize,
    height: usize,

    pub fn init(allocator: std.mem.Allocator, input: []const u8) !Map {
        const stripped = std.mem.trim(u8, input, "\n");
        var it = std.mem.splitScalar(u8, stripped, '\n');
        const width = it.peek().?.len;
        const height = std.mem.count(u8, stripped, "\n") + 1;
        var tiles = try allocator.alloc(Tile, width*height);

        var row: usize = 0;
        while (it.next()) |line| {
            for (line, 0..) |c, col| {
                switch (c) {
                    '.' => tiles[col + row*width] = Tile.Ground,
                    '#' => tiles[col + row*width] = Tile.Tree,
                    else => unreachable
                }
            }
            row += 1;
        }

        return .{
            .allocator = allocator,
            .tiles = tiles,
            .width = width,
            .height = height,
        };
    }

    pub fn deinit(self: *Map) void {
        self.allocator.free(self.tiles);
    }

    pub fn getTile(self: *const Map, x: usize, y: usize) Tile {
        return self.tiles[x+y*self.width];
    }
};

fn squareCounter(allocator: std.mem.Allocator, input: []const u8) !i32 {
    var count: i32 = 0;

    var map: Map = try .init(allocator, input);
    defer map.deinit();

    // We don't need to check the last row or col since we need at least a 2x2
    // area for a square.
    for (0..map.height-1) |y0| {
        for (0..map.width-1) |x0| {
            const top_left = map.getTile(x0, y0);
            if (top_left == Tile.Ground) {
                continue;
            }

            for (x0+1..map.width) |x1| {
                const top_right = map.getTile(x1, y0);
                if (top_right == Tile.Ground) {
                    continue;
                }

                const distance = x1 - x0;
                const y1 = y0 + distance;
                if (y1 >= map.height) {
                    continue;
                }

                const bottom_left = map.getTile(x0, y1);
                const bottom_right = map.getTile(x1, y1);

                if (bottom_left == Tile.Tree and bottom_right == Tile.Tree) {
                    count += 1;
                }
            }
        }
    }

    return count;
}

const Vec2 = struct {
    x: f32,
    y: f32,

    pub fn rotate90Clockwise(self: Vec2) Vec2 {
        return .{
            .x = self.y,
            .y = -self.x,
        };
    }

    pub fn add(self: Vec2, other: Vec2) Vec2 {
        return .{
            .x = self.x + other.x,
            .y = self.y + other.y,
        };
    }
};

fn rotatedSquareCoords(top_left: Vec2, length: usize, rotation: usize) [4]Vec2 {
    var coords: [4]Vec2 = undefined;
    const half_length = @as(f32, @floatFromInt(length)) / 2.0;
    const rot_f32: f32 = @floatFromInt(rotation);
    var last = Vec2{
        .x = -half_length + rot_f32,
        .y = -half_length,
    };
    const offset = Vec2{
        .x = half_length + top_left.x - rot_f32,
        .y = half_length + top_left.y,
    };
    for (0..4) |i| {
        coords[i] = last.add(offset);
        last = last.rotate90Clockwise();
    }
    return coords;
}

pub fn rotatedSquareCount(allocator: std.mem.Allocator, input: []const u8) !i32 {
    var count: i32 = 0;

    var map: Map = try .init(allocator, input);
    defer map.deinit();

    for (0..map.height-1) |y0| {
        for (0..map.width-1) |x0| {
            const top_left = map.getTile(x0, y0);
            if (top_left == Tile.Ground) {
                continue;
            }
            // std.debug.print("{}, {}\n", .{x0, y0});

            for (1..map.height - y0 + 1) |side_len| {
                for (0..side_len) |rotation| {
                    const left_bound = @as(i32, @intCast(x0)) - @as(i32, @intCast(rotation));
                    const right_bound = x0 + side_len - rotation;
                    const bottom_bound = y0 + side_len;
                    if (left_bound < 0 or bottom_bound >= map.height or right_bound >= map.width) {
                        // std.debug.print("a: {}, {}\n", .{side_len, rotation});
                        // std.debug.print("left={}, bottom={}, right={}\n", .{left_bound, bottom_bound, right_bound});
                        continue;
                    }

                    var is_in_square: bool = true;
                    const coords = rotatedSquareCoords(Vec2{.x=@floatFromInt(x0), .y=@floatFromInt(y0)}, side_len, rotation);
                    // std.debug.print("len={}, rot={} => {any}\n", .{side_len, rotation, coords});
                    for (coords) |coord| {
                        if (map.getTile(@floor(coord.x), @floor(coord.y)) == Tile.Ground) {
                            is_in_square = false;
                            break;
                        }
                    }

                    // std.debug.print("{}\n", .{is_in_square});
                    if (is_in_square == true) {
                        count += 1;
                    }
                }
            }
        }
    }

    return count;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const dir = std.Io.Dir.cwd();
    const content = try std.Io.Dir.readFileAlloc(dir, io, "day3-input.txt", init.gpa, .unlimited);
    defer init.gpa.free(content);

    // std.debug.print("Part 1: {}\n", .{try squareCounter(init.gpa, content)});
    std.debug.print("Part 2: {}\n", .{try rotatedSquareCount(init.gpa, content)});
}

// pub fn main() void {
//     const length = 4;
//     const coords: [4]Vec2 = rotatedSquareCoords(Vec2{.x=2, .y=0}, length, 2);
//     std.debug.print("{any}\n", .{coords});
//     for (0..5) |y| {
//         for (0..5) |x| {
//             var printed = false;
//             for (coords) |coord| {
//                 if (@as(f32, @floatFromInt(x)) == coord.x and @as(f32, @floatFromInt(y)) == coord.y) {
//                     std.debug.print("#", .{});
//                     printed = true;
//                     break;
//                 }
//             }
//             if (!printed) {
//                 std.debug.print(".", .{});
//             }
//         }
//         std.debug.print("\n", .{});
//     }
// }

test "singleSquare" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const maps = [_][]const u8 {
        \\#...#
        \\.....
        \\.....
        \\.....
        \\#...#
        ,

        \\.#..#
        \\.....
        \\.....
        \\.#..#
        \\.....
        ,

        \\.....
        \\.....
        \\.##..
        \\.##..
        \\.....
        ,

        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
        ,
    };

    for (maps) |map| {
        try expectEqual(try squareCounter(allocator, map), 1);
    }
}

test "doubleSquares" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const maps = [_][]const u8 {
        \\#..#
        \\.##.
        \\.##.
        \\#..#
        ,

        \\#...#
        \\.....
        \\..#.#
        \\.....
        \\#.#.#
        ,

        \\#...#..
        \\.......
        \\..#...#
        \\.......
        \\#...#..
        \\.......
        \\..#...#
        ,

        \\.##..
        \\.##.#
        \\.....
        \\#.##.
        \\..##.
        ,
    };

    for (maps) |map| {
        try expectEqual(try squareCounter(allocator, map), 2);
    }
}

test "fiveSquare" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const map = 
        \\#.#.#
        \\.....
        \\#.#.#
        \\.....
        \\#.#.#
        ;

    try expectEqual(try squareCounter(allocator, map), 5);
}

test "thritySquare" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const map = 
        \\#####
        \\#####
        \\#####
        \\#####
        \\#####
        ;

    try expectEqual(try squareCounter(allocator, map), 30);
}

test "rotated single square" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const maps = [_][]const u8 {
        \\#...#
        \\.....
        \\.....
        \\.....
        \\#...#
        ,

        \\.#...
        \\....#
        \\.....
        \\#....
        \\...#.
        ,

        \\..#..
        \\.....
        \\#...#
        \\.....
        \\..#..
        ,

        \\....#..
        \\.......
        \\#......
        \\.......
        \\......#
        \\.......
        \\..#....
        ,
    };

    for (maps) |map| {
        try expectEqual(1, try rotatedSquareCount(allocator, map));
    }
}

test "rotated 6 squares" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const maps = [_][]const u8 {
        \\#..#..#
        \\.......
        \\.......
        \\#..#..#
        \\.......
        \\.......
        \\#..#..#
        ,

        \\..#....
        \\....#..
        \\.#....#
        \\...#...
        \\#....#.
        \\..#....
        \\....#..
    };

    for (maps) |map| {
        try expectEqual(6, try rotatedSquareCount(allocator, map));
    }
}

test "rotated 5 squares" {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    const allocator = gpa.allocator();
    defer _ = gpa.deinit();

    const map =
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
        ;

    try expectEqual(5, try rotatedSquareCount(allocator, map));
}
