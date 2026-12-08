`timescale 1ns / 1ps

module traffic_fsm_mode1 (
    input  wire       clk,            // 100 MHz-es órajel
    input  wire       rst,            // Szinkron reset
    input  wire       tick_1hz,       // 1 másodperces ütemimpulzus
    input  wire       night_mode,     // 1 = Éjszakai mód (villogó sárga alapállapot)
    input  wire       ped_req,        // Tárolt gyalogos kérés (1 = várakozik)
    output reg        clear_ped_req,  // Impulzus a kérés törlésére, amikor elindul a váltás
    output reg  [2:0] car_light,      // [2]=Piros, [1]=Sárga, [0]=Zöld
    output reg  [1:0] ped_light,      // [1]=Piros, [0]=Zöld
    output reg  [5:0] display_sec,    // A kijelz?n (és VGA-n) megjelen? hátralév? másodperc (0..30)
    output wire       is_ped_green,   // 1, ha a gyalogosoknak zöld van (hangjelzéshez)
    output wire [2:0] current_state   // Aktuális állapot kivezetése
);

    // Állapotok kódolása
    localparam [2:0] S_CAR_GREEN  = 3'd0, // Nappali alap: Autók Zöld, gyalogosok Piros
                     S_CAR_YELLOW = 3'd1, // Autóknak folyamatos Sárga (3 mp)
                     S_ALL_RED_1  = 3'd2, // Biztonsági minden-piros átmenet (2 mp)
                     S_PED_GREEN  = 3'd3, // Gyalogosoknak Zöld (8 mp, utolsó 3 mp-ben villog!)
                     S_PED_CLEAR  = 3'd4, // Gyalogos kiürítés: mindenki Piros (3 mp)
                     S_NIGHT_IDLE = 3'd5; // Éjszakai alap: Autóknak villogó Sárga, gyalogos sötét

    // Id?tartamok másodpercben
    localparam [5:0] TIME_COOLDOWN   = 6'd30; // 30 mp védelmi id? nappal
    localparam [5:0] TIME_CAR_YELLOW = 6'd3;
    localparam [5:0] TIME_ALL_RED_1  = 6'd2;
    localparam [5:0] TIME_PED_GREEN  = 6'd8;
    localparam [5:0] TIME_PED_CLEAR  = 6'd3;

    reg [2:0] state;
    reg [5:0] phase_timer;
    reg [5:0] cooldown_timer;

    // Villogtató számláló (27 bites):
    // bit[24]: ~1.5 Hz -> gyalogos zöld utolsó 3 másodperces figyelmeztetéshez
    // bit[26]: ~0.37 Hz (~1.34 mp be / ~1.34 mp ki) -> éjszakai sárga villogáshoz
    reg [26:0] blink_cnt;
    always @(posedge clk) begin
        if (rst) begin
            blink_cnt <= 27'd0;
        end else begin
            blink_cnt <= blink_cnt + 27'd1;
        end
    end
    wire ped_blink   = blink_cnt[24];
    wire night_blink = blink_cnt[26];

    assign current_state = state;
    assign is_ped_green  = (state == S_PED_GREEN);

    // Szekvenciális állapotváltás és id?zít?k kezelése
    always @(posedge clk) begin
        if (rst) begin
            state          <= night_mode ? S_NIGHT_IDLE : S_CAR_GREEN;
            phase_timer    <= 6'd0;
            cooldown_timer <= 6'd0;
            clear_ped_req  <= 1'b0;
        end else begin
            clear_ped_req <= 1'b0;

            case (state)
                S_CAR_GREEN: begin
                    // Ha felkapcsolják az éjszakai módot, biztonságosan átlépünk éjszakai alapállapotba
                    if (night_mode) begin
                        state          <= S_NIGHT_IDLE;
                        cooldown_timer <= 6'd0;
                    end else begin
                        // Nappali 30 mp-es védelmi számláló
                        if (tick_1hz && (cooldown_timer > 6'd0)) begin
                            cooldown_timer <= cooldown_timer - 6'd1;
                        end

                        // Ha van gyalogos kérés ÉS letelt a 30 mp -> indul a váltás!
                        if (ped_req && (cooldown_timer == 6'd0)) begin
                            state         <= S_CAR_YELLOW;
                            phase_timer   <= TIME_CAR_YELLOW;
                            clear_ped_req <= 1'b1;
                        end
                    end
                end

                S_NIGHT_IDLE: begin
                    // Ha lekapcsolják az éjszakai módot, visszatérünk nappali autós zöldbe
                    if (!night_mode) begin
                        state          <= S_CAR_GREEN;
                        cooldown_timer <= 6'd0;
                    end else if (ped_req) begin
                        // Éjszaka gombnyomásra azonnal indul a biztonságos megállító fázis!
                        state         <= S_CAR_YELLOW;
                        phase_timer   <= TIME_CAR_YELLOW;
                        clear_ped_req <= 1'b1;
                    end
                end

                S_CAR_YELLOW: begin
                    if (tick_1hz) begin
                        if (phase_timer > 6'd1) begin
                            phase_timer <= phase_timer - 6'd1;
                        end else begin
                            state       <= S_ALL_RED_1;
                            phase_timer <= TIME_ALL_RED_1;
                        end
                    end
                end

                S_ALL_RED_1: begin
                    if (tick_1hz) begin
                        if (phase_timer > 6'd1) begin
                            phase_timer <= phase_timer - 6'd1;
                        end else begin
                            state       <= S_PED_GREEN;
                            phase_timer <= TIME_PED_GREEN;
                        end
                    end
                end

                S_PED_GREEN: begin
                    if (tick_1hz) begin
                        if (phase_timer > 6'd1) begin
                            phase_timer <= phase_timer - 6'd1;
                        end else begin
                            state       <= S_PED_CLEAR;
                            phase_timer <= TIME_PED_CLEAR;
                        end
                    end
                end

                S_PED_CLEAR: begin
                    if (tick_1hz) begin
                        if (phase_timer > 6'd1) begin
                            phase_timer <= phase_timer - 6'd1;
                        end else begin
                            phase_timer <= 6'd0;
                            // Attól függ?en térünk vissza alapállapotba, hogy nappal vagy éjszaka van
                            if (night_mode) begin
                                state          <= S_NIGHT_IDLE;
                                cooldown_timer <= 6'd0;
                            end else begin
                                state          <= S_CAR_GREEN;
                                cooldown_timer <= TIME_COOLDOWN;
                            end
                        end
                    end
                end

                default: begin
                    state <= S_CAR_GREEN;
                end
            endcase
        end
    end

    // Kombinációs kimeneti logika
    always @(*) begin
        case (state)
            S_CAR_GREEN: begin
                car_light   = 3'b001; // Zöld
                ped_light   = 2'b10;  // Piros
                display_sec = ped_req ? cooldown_timer : 6'd0;
            end

            S_NIGHT_IDLE: begin
                car_light   = {1'b0, night_blink, 1'b0}; // Lassabban villogó Sárga
                ped_light   = 2'b00;                     // Gyalogos lámpa sötét (kikapcsolva)
                display_sec = 6'd0;
            end

            S_CAR_YELLOW: begin
                car_light   = 3'b010; // Folyamatos Sárga
                ped_light   = 2'b10;  // Piros
                display_sec = phase_timer;
            end

            S_ALL_RED_1: begin
                car_light   = 3'b100; // Piros
                ped_light   = 2'b10;  // Piros
                display_sec = phase_timer;
            end

            S_PED_GREEN: begin
                car_light = 3'b100; // Piros
                if (phase_timer <= 6'd3) begin
                    ped_light = {1'b0, ped_blink}; // Villogó Zöld az utolsó 3 mp-ben
                end else begin
                    ped_light = 2'b01;             // Folyamatos Zöld
                end
                display_sec = phase_timer;
            end

            S_PED_CLEAR: begin
                car_light   = 3'b100; // Piros
                ped_light   = 2'b10;  // Piros (kiürítés)
                display_sec = phase_timer;
            end

            default: begin
                car_light   = 3'b100;
                ped_light   = 2'b10;
                display_sec = 6'd0;
            end
        endcase
    end

endmodule