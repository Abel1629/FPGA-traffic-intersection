`timescale 1ns / 1ps

module traffic_fsm_mode2 (
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_1hz,
    // Autos lampak: [2]=Piros, [1]=Sarga, [0]=Zold
    output reg  [2:0] main_outer_light,
    output reg        main_yield_yel,
    output reg  [2:0] main_inner_light,
    output reg  [2:0] west_light,
    output reg        west_yield_yel,
    output reg        west_right_grn,
    output reg  [2:0] east_light,
    output reg        east_yield_yel,
    output reg        east_right_grn,
    // Gyalogos lampak: [1]=Piros, [0]=Zold
    output reg  [1:0] ped_west_light,
    output reg  [1:0] ped_east_light,
    output reg  [1:0] ped_south_light,
    output reg  [1:0] ped_north_light,
    // Kijelzo adatok
    output reg  [5:0] display_sec,
    output reg  [2:0] phase_num
);

    // Allapotok (4 fo fazis + 4 sarga atmeneti fazis)
    localparam [3:0] S_PH1_GREEN  = 4'd0, // Fout egyenes+jobbra (15 mp)
                     S_PH1_YELLOW = 4'd1, // Atmenet (2 mp)
                     S_PH2_GREEN  = 4'd2, // Fout balra + mellekut jobbra segedzold (10 mp)
                     S_PH2_YELLOW = 4'd3, // Atmenet (2 mp)
                     S_PH3_GREEN  = 4'd4, // Nyugati mellekut (10 mp)
                     S_PH3_YELLOW = 4'd5, // Atmenet (2 mp)
                     S_PH4_GREEN  = 4'd6, // Keleti mellekut (10 mp)
                     S_PH4_YELLOW = 4'd7; // Atmenet (2 mp)

    localparam [5:0] T_PH1    = 6'd15;
    localparam [5:0] T_PH2    = 6'd10;
    localparam [5:0] T_PH3    = 6'd10;
    localparam [5:0] T_PH4    = 6'd10;
    localparam [5:0] T_YELLOW = 6'd2;

    reg [3:0] state;
    reg [5:0] timer;

    // Villogtato szamlalo (26 bites):
    // bit[24]: ~1.5 Hz -> gyalogos zold utolso 3 mp figyelmeztetese
    // bit[25]: ~0.75 Hz -> autos sarga es jobbra kanyarodasi segedzold kozos villogasa
    reg [25:0] blink_cnt;
    always @(posedge clk) begin
        if (rst)
            blink_cnt <= 26'd0;
        else
            blink_cnt <= blink_cnt + 26'd1;
    end
    wire blink_ped  = blink_cnt[24];
    wire blink_slow = blink_cnt[25];

    // Szekvencialis allapotvaltas
    always @(posedge clk) begin
        if (rst) begin
            state <= S_PH1_GREEN;
            timer <= T_PH1;
        end else if (tick_1hz) begin
            if (timer > 6'd1) begin
                timer <= timer - 6'd1;
            end else begin
                case (state)
                    S_PH1_GREEN:  begin state <= S_PH1_YELLOW; timer <= T_YELLOW; end
                    S_PH1_YELLOW: begin state <= S_PH2_GREEN;  timer <= T_PH2;    end
                    S_PH2_GREEN:  begin state <= S_PH2_YELLOW; timer <= T_YELLOW; end
                    S_PH2_YELLOW: begin state <= S_PH3_GREEN;  timer <= T_PH3;    end
                    S_PH3_GREEN:  begin state <= S_PH3_YELLOW; timer <= T_YELLOW; end
                    S_PH3_YELLOW: begin state <= S_PH4_GREEN;  timer <= T_PH4;    end
                    S_PH4_GREEN:  begin state <= S_PH4_YELLOW; timer <= T_YELLOW; end
                    S_PH4_YELLOW: begin state <= S_PH1_GREEN;  timer <= T_PH1;    end
                    default:      begin state <= S_PH1_GREEN;  timer <= T_PH1;    end
                endcase
            end
        end
    end

    // Kombinacios kimeneti logika
    always @(*) begin
        // Alapertelmezett biztonsagos allapot: mindenki Piros, kiegeszito lampak sotetek
        main_outer_light = 3'b100;
        main_yield_yel   = 1'b0;
        main_inner_light = 3'b100;
        west_light       = 3'b100;
        west_yield_yel   = 1'b0;
        west_right_grn   = 1'b0;
        east_light       = 3'b100;
        east_yield_yel   = 1'b0;
        east_right_grn   = 1'b0;
        ped_west_light   = 2'b10;
        ped_east_light   = 2'b10;
        ped_south_light  = 2'b10;
        ped_north_light  = 2'b10;
        display_sec      = timer;
        phase_num        = 3'd1;

        case (state)
            // 1. FAZIS: Fout egyenes+jobbra (15 mp), Ny-K zebrak 8 mp-ig Zoldek (15..8)
            S_PH1_GREEN: begin
                phase_num        = 3'd1;
                main_outer_light = 3'b001; // Zold
                if (timer >= 6'd11) begin
                    ped_west_light = 2'b01;      // Folyamatos Zold (15..11)
                    ped_east_light = 2'b01;
                    main_yield_yel = blink_slow; // Sarga elsobbsegadas villog
                end else if (timer >= 6'd8) begin
                    ped_west_light = {1'b0, blink_ped}; // Villogo Zold (10, 9, 8)
                    ped_east_light = {1'b0, blink_ped};
                    main_yield_yel = blink_slow;        // Sarga meg villog, amig a zebra zold!
                end else begin
                    ped_west_light = 2'b10; // Piros (7..1)
                    ped_east_light = 2'b10;
                    main_yield_yel = 1'b0;  // Ha a gyalogos piros, a sarga elalszik!
                end
            end

            S_PH1_YELLOW: begin
                phase_num        = 3'd1;
                main_outer_light = 3'b010; // Sarga
            end

            // 2. FAZIS: Fout balra kanyarodó (10 mp) + mellekutak jobbra segedzold villog
            S_PH2_GREEN: begin
                phase_num        = 3'd2;
                main_inner_light = 3'b001;     // Zold
                west_right_grn   = blink_slow; // Villogo zold jobbra nyil
                east_right_grn   = blink_slow;
            end

            S_PH2_YELLOW: begin
                phase_num        = 3'd2;
                main_inner_light = 3'b010; // Sarga
            end

            // 3. FAZIS: Nyugati mellekut (10 mp), Deli zebra 8 mp-ig Zold (10..3)
            S_PH3_GREEN: begin
                phase_num  = 3'd3;
                west_light = 3'b001; // Zold
                if (timer >= 6'd6) begin
                    ped_south_light = 2'b01;      // Folyamatos Zold (10..6)
                    west_yield_yel  = blink_slow; // Sarga villog
                end else if (timer >= 6'd3) begin
                    ped_south_light = {1'b0, blink_ped}; // Villogo Zold (5, 4, 3)
                    west_yield_yel  = blink_slow;        // Sarga meg villog
                end else begin
                    ped_south_light = 2'b10; // Piros (2, 1)
                    west_yield_yel  = 1'b0;  // Zebra piros -> sarga elalszik!
                end
            end

            S_PH3_YELLOW: begin
                phase_num  = 3'd3;
                west_light = 3'b010; // Sarga
            end

            // 4. FAZIS: Keleti mellekut (10 mp), Eszaki zebra 8 mp-ig Zold (10..3)
            S_PH4_GREEN: begin
                phase_num  = 3'd4;
                east_light = 3'b001; // Zold
                if (timer >= 6'd6) begin
                    ped_north_light = 2'b01;      // Folyamatos Zold (10..6)
                    east_yield_yel  = blink_slow; // Sarga villog
                end else if (timer >= 6'd3) begin
                    ped_north_light = {1'b0, blink_ped}; // Villogo Zold (5, 4, 3)
                    east_yield_yel  = blink_slow;        // Sarga meg villog
                end else begin
                    ped_north_light = 2'b10; // Piros (2, 1)
                    east_yield_yel  = 1'b0;  // Zebra piros -> sarga elalszik!
                end
            end

            S_PH4_YELLOW: begin
                phase_num  = 3'd4;
                east_light = 3'b010; // Sarga
            end

            default: begin
                phase_num = 3'd1;
            end
        endcase
    end

endmodule