`timescale 1ns / 1ps

module vga_renderer_mode1 (
    input  wire               video_on,     // 1, ha látható pixelen vagyunk
    input  wire [9:0]         pixel_x,      // 0..639
    input  wire [9:0]         pixel_y,      // 0..479
    input  wire               night_mode,   // 1 = Éjszakai mód
    input  wire [2:0]         car_light,    // [2]=Piros, [1]=Sárga, [0]=Zöld
    input  wire [1:0]         ped_light,    // [1]=Piros, [0]=Zöld
    input  wire [5:0]         display_sec,  // Hátralév? másodperc (0..30)
    input  wire               ped_req,      // 1, ha a gyalogos kérés aktív
    // Szimulált objektumok koordinátái
    input  wire signed [10:0] car0_y,
    input  wire signed [10:0] car1_y,
    input  wire signed [10:0] car2_y,
    input  wire signed [10:0] ped0_x,
    input  wire signed [10:0] ped1_x,
    input  wire signed [10:0] ped2_x,
    input  wire signed [10:0] ped3_x,
    output reg  [3:0]         vga_r,
    output reg  [3:0]         vga_g,
    output reg  [3:0]         vga_b
);

    // Színpaletta (12-bites RGB)
    localparam [11:0] C_BLACK          = 12'h000;
    localparam [11:0] C_GRASS_DAY      = 12'h142;
    localparam [11:0] C_GRASS_NIGHT    = 12'h021;
    localparam [11:0] C_ASPHALT_DAY    = 12'h333;
    localparam [11:0] C_ASPHALT_NIGHT  = 12'h222;
    localparam [11:0] C_SIDEWALK_DAY   = 12'h777; // Világosszürke járda
    localparam [11:0] C_SIDEWALK_NIGHT = 12'h444;
    localparam [11:0] C_CURB_DAY       = 12'h555; // Járdaszegély
    localparam [11:0] C_CURB_NIGHT     = 12'h333;
    localparam [11:0] C_WHITE_DAY      = 12'hEEE;
    localparam [11:0] C_WHITE_NIGHT    = 12'hBBB;
    localparam [11:0] C_BOX_BG         = 12'h111;
    localparam [11:0] C_RED_ON         = 12'hF11;
    localparam [11:0] C_RED_OFF        = 12'h400;
    localparam [11:0] C_YEL_ON         = 12'hFD0;
    localparam [11:0] C_YEL_OFF        = 12'h430;
    localparam [11:0] C_GRN_ON         = 12'h1E3;
    localparam [11:0] C_GRN_OFF        = 12'h031;
    localparam [11:0] C_CYAN           = 12'h2DE;

    // Autók és gyalogosok színei
    localparam [11:0] C_CAR0           = 12'h27F; // Élénk kék autó
    localparam [11:0] C_CAR1           = 12'hF61; // Narancssárga autó
    localparam [11:0] C_CAR2           = 12'hE2B; // Bíbor/lila autó
    localparam [11:0] C_CAR_GLASS      = 12'h124; // Szélvéd?
    localparam [11:0] C_PED_LR         = 12'hFE3; // Balról jobbra haladó gyalogosok (sárga kör)
    localparam [11:0] C_PED_RL         = 12'h3EF; // Jobbról balra haladó gyalogosok (cián kör)

    wire [11:0] c_grass    = night_mode ? C_GRASS_NIGHT    : C_GRASS_DAY;
    wire [11:0] c_asphalt  = night_mode ? C_ASPHALT_NIGHT  : C_ASPHALT_DAY;
    wire [11:0] c_sidewalk = night_mode ? C_SIDEWALK_NIGHT : C_SIDEWALK_DAY;
    wire [11:0] c_curb     = night_mode ? C_CURB_NIGHT     : C_CURB_DAY;
    wire [11:0] c_road_mk  = night_mode ? C_WHITE_NIGHT    : C_WHITE_DAY;

    // =========================================================================
    // 1. ÚTTEST, JÁRDA, ZEBRA ÉS IRÁNYNYILAK
    // =========================================================================
    wire on_road        = (pixel_x >= 10'd240) && (pixel_x < 10'd400);
    wire on_road_border = ((pixel_x >= 10'd240 && pixel_x < 10'd244) ||
                           (pixel_x >= 10'd396 && pixel_x < 10'd400));

    // Nyugat-Keleti járda az út két oldalán (Y = 205..275)
    wire on_sidewalk      = !on_road && (pixel_y >= 10'd205) && (pixel_y < 10'd275);
    wire on_sidewalk_curb = !on_road && (((pixel_y >= 10'd205) && (pixel_y < 10'd209)) ||
                                         ((pixel_y >= 10'd271) && (pixel_y < 10'd275)));

    // Zebra (Y = 210..270)
    wire on_zebra = (pixel_x >= 10'd250) && (pixel_x < 10'd390) &&
                    (pixel_y >= 10'd210) && (pixel_y < 10'd270) &&
                    (((pixel_x - 10'd250) % 10'd24) < 10'd12);

    // Megállóvonal (Y = 282..288)
    wire on_stop_line = (pixel_x >= 10'd246) && (pixel_x < 10'd394) &&
                        (pixel_y >= 10'd282) && (pixel_y < 10'd288);

    // Iránynyilak
    wire arrow1_stem = (pixel_x >= 10'd316) && (pixel_x < 10'd324) &&
                       (pixel_y >= 10'd360) && (pixel_y < 10'd395);
    wire arrow1_head = (pixel_y >= 10'd340) && (pixel_y < 10'd360) &&
                       (pixel_x >= (10'd320 - (pixel_y - 10'd340))) &&
                       (pixel_x <= (10'd320 + (pixel_y - 10'd340)));

    wire arrow2_stem = (pixel_x >= 10'd316) && (pixel_x < 10'd324) &&
                       (pixel_y >= 10'd110) && (pixel_y < 10'd145);
    wire arrow2_head = (pixel_y >= 10'd90)  && (pixel_y < 10'd110) &&
                       (pixel_x >= (10'd320 - (pixel_y - 10'd90))) &&
                       (pixel_x <= (10'd320 + (pixel_y - 10'd90)));

    wire on_arrows = arrow1_stem || arrow1_head || arrow2_stem || arrow2_head;

    // =========================================================================
    // 2. AUTÓS JELZ?LÁMPA (Jobb oldalon a járda alatt: X = 415..445, Y = 285..365)
    // =========================================================================
    wire car_box = (pixel_x >= 10'd415) && (pixel_x < 10'd445) &&
                   (pixel_y >= 10'd285) && (pixel_y < 10'd365);

    wire car_lamp_red = (pixel_x >= 10'd421) && (pixel_x < 10'd439) &&
                        (pixel_y >= 10'd292) && (pixel_y < 10'd310);
    wire car_lamp_yel = (pixel_x >= 10'd421) && (pixel_x < 10'd439) &&
                        (pixel_y >= 10'd316) && (pixel_y < 10'd334);
    wire car_lamp_grn = (pixel_x >= 10'd421) && (pixel_x < 10'd439) &&
                        (pixel_y >= 10'd340) && (pixel_y < 10'd358);

    // =========================================================================
    // 3. GYALOGOS JELZ?LÁMPÁK (Feljebb tolva a járda FÖLÉ: Y = 142..198!)
    // =========================================================================
    wire ped_l_box = (pixel_x >= 10'd200) && (pixel_x < 10'd226) &&
                     (pixel_y >= 10'd142) && (pixel_y < 10'd198);
    wire ped_l_red = (pixel_x >= 10'd205) && (pixel_x < 10'd221) &&
                     (pixel_y >= 10'd148) && (pixel_y < 10'd164);
    wire ped_l_grn = (pixel_x >= 10'd205) && (pixel_x < 10'd221) &&
                     (pixel_y >= 10'd174) && (pixel_y < 10'd190);

    wire ped_r_box = (pixel_x >= 10'd414) && (pixel_x < 10'd440) &&
                     (pixel_y >= 10'd142) && (pixel_y < 10'd198);
    wire ped_r_red = (pixel_x >= 10'd419) && (pixel_x < 10'd435) &&
                     (pixel_y >= 10'd148) && (pixel_y < 10'd164);
    wire ped_r_grn = (pixel_x >= 10'd419) && (pixel_x < 10'd435) &&
                     (pixel_y >= 10'd174) && (pixel_y < 10'd190);

    // =========================================================================
    // 4. SZIMULÁLT 3 AUTÓ (Négyzetek/téglalapok szélvéd?vel, X = 304..336)
    // =========================================================================
    wire signed [10:0] spx = {1'b0, pixel_x};
    wire signed [10:0] spy = {1'b0, pixel_y};

    wire on_car0       = (spx >= 11'sd304) && (spx < 11'sd336) && (spy >= car0_y) && (spy < car0_y + 11'sd46);
    wire on_car0_glass = (spx >= 11'sd308) && (spx < 11'sd332) && (spy >= car0_y + 11'sd8) && (spy < car0_y + 11'sd18);

    wire on_car1       = (spx >= 11'sd304) && (spx < 11'sd336) && (spy >= car1_y) && (spy < car1_y + 11'sd46);
    wire on_car1_glass = (spx >= 11'sd308) && (spx < 11'sd332) && (spy >= car1_y + 11'sd8) && (spy < car1_y + 11'sd18);

    wire on_car2       = (spx >= 11'sd304) && (spx < 11'sd336) && (spy >= car2_y) && (spy < car2_y + 11'sd46);
    wire on_car2_glass = (spx >= 11'sd308) && (spx < 11'sd332) && (spy >= car2_y + 11'sd8) && (spy < car2_y + 11'sd18);

    // =========================================================================
    // 5. SZIMULÁLT 4 GYALOGOS (Kisebb körök R = 8 px, dx^2 + dy^2 <= 64)
    // =========================================================================
    // Balról jobbra haladó 2 gyalogos: Y középpont = 224
    wire signed [10:0] p0_dx = spx - ped0_x;
    wire signed [10:0] p0_dy = spy - 11'sd224;
    wire on_ped0 = ((p0_dx * p0_dx) + (p0_dy * p0_dy)) <= 22'sd64;

    wire signed [10:0] p1_dx = spx - ped1_x;
    wire signed [10:0] p1_dy = spy - 11'sd224;
    wire on_ped1 = ((p1_dx * p1_dx) + (p1_dy * p1_dy)) <= 22'sd64;

    // Jobbról balra haladó 2 gyalogos: Y középpont = 256
    wire signed [10:0] p2_dx = spx - ped2_x;
    wire signed [10:0] p2_dy = spy - 11'sd256;
    wire on_ped2 = ((p2_dx * p2_dx) + (p2_dy * p2_dy)) <= 22'sd64;

    wire signed [10:0] p3_dx = spx - ped3_x;
    wire signed [10:0] p3_dy = spy - 11'sd256;
    wire on_ped3 = ((p3_dx * p3_dx) + (p3_dy * p3_dy)) <= 22'sd64;

    // =========================================================================
    // 6. VISSZASZÁMLÁLÓ (Bal fels? sarok)
    // =========================================================================
    wire [3:0] tens = display_sec / 6'd10;
    wire [3:0] ones = display_sec % 6'd10;

    function [6:0] decode_7seg;
        input [3:0] digit;
        begin
            case (digit)
                4'd0: decode_7seg = 7'b0111111;
                4'd1: decode_7seg = 7'b0000110;
                4'd2: decode_7seg = 7'b1011011;
                4'd3: decode_7seg = 7'b1001111;
                4'd4: decode_7seg = 7'b1100110;
                4'd5: decode_7seg = 7'b1101101;
                4'd6: decode_7seg = 7'b1111101;
                4'd7: decode_7seg = 7'b0000111;
                4'd8: decode_7seg = 7'b1111111;
                4'd9: decode_7seg = 7'b1101111;
                default: decode_7seg = 7'b0000000;
            endcase
        end
    endfunction

    function is_digit_pixel;
        input [9:0] px, py, x0, y0;
        input [6:0] segs;
        reg seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g;
        begin
            seg_a = segs[0] && (px >= x0+4  && px < x0+26) && (py >= y0    && py < y0+5);
            seg_b = segs[1] && (px >= x0+25 && px < x0+30) && (py >= y0+4  && py < y0+25);
            seg_c = segs[2] && (px >= x0+25 && px < x0+30) && (py >= y0+29 && py < y0+50);
            seg_d = segs[3] && (px >= x0+4  && px < x0+26) && (py >= y0+49 && py < y0+54);
            seg_e = segs[4] && (px >= x0    && px < x0+5)  && (py >= y0+29 && py < y0+50);
            seg_f = segs[5] && (px >= x0    && px < x0+5)  && (py >= y0+4  && py < y0+25);
            seg_g = segs[6] && (px >= x0+4  && px < x0+26) && (py >= y0+24 && py < y0+29);
            is_digit_pixel = seg_a || seg_b || seg_c || seg_d || seg_e || seg_f || seg_g;
        end
    endfunction

    wire hud_box   = (pixel_x >= 10'd25) && (pixel_x < 10'd125) &&
                     (pixel_y >= 10'd25) && (pixel_y < 10'd125);
    wire digit_10  = is_digit_pixel(pixel_x, pixel_y, 10'd38, 10'd35, decode_7seg(tens));
    wire digit_1   = is_digit_pixel(pixel_x, pixel_y, 10'd80, 10'd35, decode_7seg(ones));
    wire req_bar   = (pixel_x >= 10'd38) && (pixel_x < 10'd110) &&
                     (pixel_y >= 10'd102) && (pixel_y < 10'd114);

    // =========================================================================
    // 7. PIXEL SZÍN KIVÁLASZTÁSA (Rétegzett sorrend)
    // =========================================================================
    reg [11:0] rgb;

    always @(*) begin
        if (!video_on) begin
            rgb = C_BLACK;
        end else if (digit_10 || digit_1) begin
            rgb = C_CYAN;
        end else if (req_bar) begin
            rgb = ped_req ? C_YEL_ON : 12'h222;
        end else if (hud_box) begin
            rgb = C_BOX_BG;

        // --- Jelz?lámpák ---
        end else if (car_lamp_red) begin
            rgb = car_light[2] ? C_RED_ON : C_RED_OFF;
        end else if (car_lamp_yel) begin
            rgb = car_light[1] ? C_YEL_ON : C_YEL_OFF;
        end else if (car_lamp_grn) begin
            rgb = car_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (car_box) begin
            rgb = C_BOX_BG;
        end else if (ped_l_red || ped_r_red) begin
            rgb = ped_light[1] ? C_RED_ON : C_RED_OFF;
        end else if (ped_l_grn || ped_r_grn) begin
            rgb = ped_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (ped_l_box || ped_r_box) begin
            rgb = C_BOX_BG;

        // --- Szimulált gyalogosok és autók ---
        end else if (on_ped0 || on_ped1) begin
            rgb = C_PED_LR;
        end else if (on_ped2 || on_ped3) begin
            rgb = C_PED_RL;
        end else if (on_car0_glass || on_car1_glass || on_car2_glass) begin
            rgb = C_CAR_GLASS;
        end else if (on_car0) begin
            rgb = C_CAR0;
        end else if (on_car1) begin
            rgb = C_CAR1;
        end else if (on_car2) begin
            rgb = C_CAR2;

        // --- Útburkolat, zebra és járda ---
        end else if (on_road_border || on_zebra || on_stop_line || on_arrows) begin
            rgb = c_road_mk;
        end else if (on_road) begin
            rgb = c_asphalt;
        end else if (on_sidewalk_curb) begin
            rgb = c_curb;
        end else if (on_sidewalk) begin
            rgb = c_sidewalk;
        end else begin
            rgb = c_grass;
        end

        vga_r = rgb[11:8];
        vga_g = rgb[7:4];
        vga_b = rgb[3:0];
    end

endmodule