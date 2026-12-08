`timescale 1ns / 1ps

module seven_seg_driver (
    input  wire       clk,      // 100 MHz-es órajel
    input  wire       rst,      // Szinkron reset
    input  wire [5:0] number,   // Megjelenítend? szám (0..63)
    output reg  [6:0] seg,      // Szegmensek: {CG, CF, CE, CD, CC, CB, CA} (aktív alacsony!)
    output wire       dp,       // Tizedespont (kikapcsolva = 1)
    output reg  [7:0] an        // Anódok: melyik számjegy aktív éppen (aktív alacsony!)
);

    assign dp = 1'b1; // Tizedespont mindig ki van kapcsolva

    // Két számjegyre bontás (tízesek és egyesek)
    wire [3:0] tens = number / 6'd10;
    wire [3:0] ones = number % 6'd10;

    // Multiplexáló számláló (~1 kHz-es frissítés a két digit között, hogy ne vibráljon)
    reg [16:0] refresh_cnt;

    always @(posedge clk) begin
        if (rst) begin
            refresh_cnt <= 17'd0;
        end else begin
            refresh_cnt <= refresh_cnt + 17'd1;
        end
    end

    wire digit_sel = refresh_cnt[16]; // ~760 Hz-en váltogat a 0. és 1. digit között
    reg [3:0] current_bcd;

    always @(*) begin
        if (digit_sel == 1'b0) begin
            an          = 8'b1111_1110; // Jobb széls? digit (AN[0] = egyesek)
            current_bcd = ones;
        end else begin
            an          = 8'b1111_1101; // Jobbról második digit (AN[1] = tízesek)
            current_bcd = tens;
        end
    end

    // BCD -> 7-szegmens dekóder (aktív alacsony: 0 = világít, 1 = sötét)
    // Bit sorrend: [6]=CG, [5]=CF, [4]=CE, [3]=CD, [2]=CC, [1]=CB, [0]=CA
    always @(*) begin
        case (current_bcd)
            4'd0: seg = 7'b1000000;
            4'd1: seg = 7'b1111001;
            4'd2: seg = 7'b0100100;
            4'd3: seg = 7'b0110000;
            4'd4: seg = 7'b0011001;
            4'd5: seg = 7'b0010010;
            4'd6: seg = 7'b0000010;
            4'd7: seg = 7'b1111000;
            4'd8: seg = 7'b0000000;
            4'd9: seg = 7'b0010000;
            default: seg = 7'b1111111;
        endcase
    end

endmodule