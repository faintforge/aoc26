const std = @import("std");
const expect = std.testing.expect;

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

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const dir = std.Io.Dir.cwd();
    const content = try std.Io.Dir.readFileAlloc(dir, io, "day3-input.txt", init.gpa, .unlimited);
    defer init.gpa.free(content);

    std.debug.print("Part 1: {}\n", .{try squareCounter(init.gpa, content)});
}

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
        try expect(try squareCounter(allocator, map) == 1);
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
        try expect(try squareCounter(allocator, map) == 2);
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

    try expect(try squareCounter(allocator, map) == 5);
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

    try expect(try squareCounter(allocator, map) == 30);
}
