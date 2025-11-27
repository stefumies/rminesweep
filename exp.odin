package exp

import "core:fmt"
import rl "vendor:raylib"

COLS :: 10
ROWS :: 10
SC_W :: 400
SC_H :: 400
CELL_WIDTH :: SC_W / COLS
CELL_HEIGHT :: SC_H / ROWS

Vector2i :: struct {
    x: int,
    y: int
}

Cell :: struct {
    index : Vector2i,
    has_mine : bool,
    revealed : bool,
    flagged: bool,
    nearby_mines: int
}

AssetType :: enum {
    Sound,
    Texture
}

Asset :: union {
    rl.Sound,
    rl.Texture
}

GameState :: enum {
    PLAYING,
    LOOSE,
    WIN
}

no_of_mines_present :=  i32(ROWS * COLS * 0.1)
number_of_mines_to_place : i32 = no_of_mines_present
no_of_revealed_tiles:i32
game_state:GameState
assets: map[cstring]Asset
grid: [COLS][ROWS]Cell
time_game_began:f64
time_game_ended:f64


load_asset :: proc(t: AssetType, name: cstring) -> Asset {
    apath := fmt.ctprintf("./assets/%s", name)
    asset: Asset
    switch t {
    case AssetType.Sound:
        asset = rl.LoadSound(apath)
    case AssetType.Texture:
        asset = rl.LoadTexture(apath)
    }
    return asset
}

init_assets :: proc() {
    assets["flag"] = load_asset(AssetType.Texture, "flag.png")
    assets["dig1"] = load_asset(AssetType.Sound, "dig1.wav")
    assets["dig2"] = load_asset(AssetType.Sound, "dig2.wav")
    assets["explosion"] = load_asset(AssetType.Sound, "explosion.wav")
    assets["win"] = load_asset(AssetType.Sound, "win.wav")
}

get_asset :: proc (name: cstring, $T: typeid) -> T {
    switch t in assets[name] {
    case rl.Texture:
        when T == rl.Texture do return t
        else do panic(fmt.tprintf("Asset '%s' is a Texture, not %v", name, typeid_of(T)))
    case rl.Sound:
        when T == rl.Sound do return t
        else do panic(fmt.tprintf("Asset '%s' is a Sound, not %v", name, typeid_of(T)))
    }
    panic(fmt.tprintf("Asset '%s' is not of requested type", name))
}

init_grid :: proc() {
    for x in 0 ..< COLS {
        for y in 0 ..< ROWS {
            grid[x][y] = Cell{
                index = { x, y },
                nearby_mines =  -1
            }
        }
    }
}

flood_clear_grid_from :: proc(x, y: int) {
    for xx in -1 ..< 2 {
        for yy in -1 ..< 2 {
            if xx == 0 || yy == 0 {
                continue
            }
            if index_is_valid({ x + xx, y + yy }) == false {
                continue
            }
            if grid[x + xx][y + yy].revealed == false{
                reveal_cell(grid[x + xx][y + yy])
            }
        }
    }
}

index_is_valid :: proc(ix: Vector2i) -> bool {
    x := ix.x
    y := ix.y
    return x >= 0 && x < COLS && y >= 0 && y < ROWS
}

draw_cell :: proc(c: Cell) {
    if c.revealed {
        if c.has_mine {
            rl.DrawRectangle(i32(c.index.x) * CELL_WIDTH, i32(c.index.y) * CELL_HEIGHT, CELL_WIDTH, CELL_HEIGHT, rl.RED)
        } else {
            rl.DrawRectangle(i32(c.index.x) * CELL_WIDTH, i32(c.index.y) * CELL_HEIGHT, CELL_WIDTH, CELL_HEIGHT, rl.LIGHTGRAY)
            if c.nearby_mines > 0 {
                rl.DrawText(rl.TextFormat("%d", c.nearby_mines), i32(c.index.x * CELL_WIDTH + 12), i32(c.index.y * CELL_HEIGHT + 4), CELL_HEIGHT - 8, rl.DARKGRAY)
            }
        }
    } else if c.flagged  {

        flag_sprite := get_asset("flag", rl.Texture)
        src_rec := rl.Rectangle { 0, 0, f32(flag_sprite.width), f32(flag_sprite.height) }
        dest_rec := rl.Rectangle {
            f32(c.index.x) * CELL_WIDTH,
            f32(c.index.y) * CELL_HEIGHT,
            CELL_WIDTH,
            CELL_HEIGHT,
        }
        rl.DrawTexturePro(flag_sprite, src_rec, dest_rec, { }, 0, rl.Fade(rl.WHITE, 0.5))
    }
    rl.DrawRectangleLines(i32(c.index.x) * CELL_WIDTH, i32(c.index.y) * CELL_HEIGHT, CELL_WIDTH, CELL_HEIGHT, rl.BLACK)
}

reveal_cell :: proc(c: Cell) {
    if grid[c.index.x][c.index.y].flagged {
        return
    }
    grid[c.index.x][c.index.y].revealed = true
    if grid[c.index.x][c.index.y].has_mine {
        rl.PlaySound(get_asset("explosion", rl.Sound))
        game_state = .LOOSE
        time_game_ended = rl.GetTime()
    } else {
        if grid[c.index.x][c.index.y].nearby_mines == 0 {
            flood_clear_grid_from(c.index.x, c.index.y)
        }

        no_of_revealed_tiles += 1

        if no_of_revealed_tiles >= ROWS * COLS - no_of_mines_present {
            game_state = .WIN
            time_game_ended = rl.GetTime()
        }
    }
}

flag_cell :: proc(c: Cell) {
    if grid[c.index.x][c.index.y].revealed {
        return
    }
    grid[c.index.x][c.index.y].flagged = !grid[c.index.x][c.index.y].flagged
}

draw :: proc() {

    l_msg := fmt.ctprint("YOU LOOSE!")
    w_msg := fmt.ctprint("YOU WIN!")
    r_msg := fmt.ctprint("Press 'r' to play again!")
    tm := int(time_game_ended - time_game_began) / 60
    ts := int(time_game_ended - time_game_began) - tm * 60

    for x in 0 ..< COLS {
        for y in 0 ..< ROWS {
            draw_cell(grid[x][y])
        }
    }

    if game_state == .LOOSE {
        rl.DrawRectangle(0, 0, SC_W, SC_H, rl.Fade(rl.WHITE, 0.8))
        rl.DrawText(l_msg, (SC_W / 2 - rl.MeasureText(l_msg, 20) / 2), SC_H / 2 - 10, 20, rl.DARKGRAY)
        rl.DrawText(r_msg, (SC_W / 2 - rl.MeasureText(r_msg, 20) / 2), SC_H * 0.75 - 10, 20, rl.DARKGRAY)
        rl.DrawText(rl.TextFormat("Time taken: %d minutes, %d seconds", tm, ts), 20, SC_H - 40, 20, rl.DARKGRAY)
    }
    if game_state == .WIN {
        rl.PlaySound(get_asset("win", rl.Sound))
        rl.DrawRectangle(0, 0, SC_W, SC_H, rl.Fade(rl.WHITE, 0.8))
        rl.DrawText(w_msg, (SC_W / 2 - rl.MeasureText(w_msg, 20) / 2), SC_H / 2 - 10, 20, rl.DARKGRAY)
        rl.DrawText(r_msg, (SC_W / 2 - rl.MeasureText(r_msg, 20) / 2), SC_H * 0.75 - 10, 20, rl.DARKGRAY)
        rl.DrawText(rl.TextFormat("Time taken: %d minutes, %d seconds", tm, ts), 20, SC_H - 40, 20, rl.DARKGRAY)
    }
}

update :: proc() {
    if rl.IsKeyPressed(.R){
        init_game()
    }

    if rl.IsMouseButtonPressed(.LEFT){
        rl.PlaySound(get_asset("dig1", rl.Sound))
        mpos := rl.GetMousePosition()
        location := Vector2i{ int(mpos.x / CELL_WIDTH), int(mpos.y / CELL_HEIGHT) }
        if game_state == .PLAYING && index_is_valid(location) {
            reveal_cell(grid[location.x][location.y])
        }
    } else if rl.IsMouseButtonPressed(.RIGHT) {
        rl.PlaySound(get_asset("dig2", rl.Sound))
        mpos := rl.GetMousePosition()
        location := Vector2i{ int(mpos.x / CELL_WIDTH), int(mpos.y / CELL_HEIGHT) }
        if game_state == .PLAYING && index_is_valid(location) {
            flag_cell(grid[location.x][location.y])
        }
    }
}

place_mines :: proc() {
    for number_of_mines_to_place > 0 {
        rpos_x := rl.GetRandomValue(0, COLS - 1)
        rpos_y := rl.GetRandomValue(0, ROWS - 1)
        if grid[rpos_x][rpos_y].has_mine == false {
            grid[rpos_x][rpos_y].has_mine = true
            number_of_mines_to_place -= 1
        }
    }
}

get_neighbouring_mines :: proc(x, y:int) -> int {
    no_of_mines := 0
    for xx in -1 ..< 2 {
        for yy in -1 ..< 2 {
            if xx == 0 && yy == 0 {
                continue
            }
            if index_is_valid({ x + xx, y + yy }) == false{
                continue
            }
            if grid[x + xx][y + yy].has_mine {
                no_of_mines += 1
            }
        }
    }
    return no_of_mines
}

check_for_nearby_mines :: proc() {
    for x in 0 ..< COLS {
        for y in 0 ..< ROWS {
            if grid[x][y].has_mine == false  {
                grid[x][y].nearby_mines = get_neighbouring_mines(x, y)
            }
        }
    }
}

init_game :: proc() {
    game_state = .PLAYING
    number_of_mines_to_place = no_of_mines_present
    no_of_revealed_tiles = 0
    init_grid()
    init_assets()
    place_mines()
    check_for_nearby_mines()
    time_game_began = rl.GetTime()
}

main :: proc() {
    rl.InitWindow(SC_W, SC_H, "Minesweeper")
    rl.InitAudioDevice()
    init_game()
    for !rl.WindowShouldClose() {
        dt := rl.GetFrameTime()
        rl.BeginDrawing()
        rl.ClearBackground(rl.WHITE)
        update()
        draw()
        rl.EndDrawing()
    }
    rl.CloseWindow()
}
