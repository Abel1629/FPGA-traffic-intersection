`timescale 1ns / 1ps

module vga_renderer_mode2 (
    input  wire       video_on,
    input  wire [9:0] pixel_x,
    input  wire [9:0] pixel_y,
    // Autós lámpák: [2]=Piros, [1]=Sárga, [0]=Zöld
    input  wire [2:0] main_outer_light, // F?út (É és D) küls? sávok (egyenes + jobbra)
    input  wire       main_yield_yel,   // F?út mellett villogó sárga (els?bbségadás gyalogosnak)
    input  wire [2:0] main_inner_light, // F?út (É és D) bels? sávok (balra kanyarodó)
    input  wire [2:0] west_light,       // Nyugati mellékút f? lámpa
    input  wire       west_yield_yel,   // Nyugati mellékút villogó sárga
    input  wire       west_right_grn,   // Nyugati mellékút jobbra kanyarodó zöld segédnyíl
    input  wire [2:0] east_light,       // Keleti mellékút f? lámpa
    input  wire       east_yield_yel,   // Keleti mellékút villogó sárga
    input  wire       east_right_grn,   // Keleti mellékút jobbra kanyarodó zöld segédnyíl
    // Gyalogos lámpák: [1]=Piros, [0]=Zöld
    input  wire [1:0] ped_west_light,   // Nyugati zebra (függ?leges)
    input  wire [1:0] ped_east_light,   // Keleti zebra (függ?leges)
    input  wire [1:0] ped_south_light,  // Déli zebra (vízszintes, alsó)
    input  wire [1:0] ped_north_light,  // Északi zebra (vízszintes, fels?)
    // Kijelz? adatok
    input  wire [5:0] display_sec,      // Autós fázis visszaszámlálója
    input  wire [2:0] phase_num,        // Aktuális fázis száma (1..4)
    output reg  [3:0] vga_r,
    output reg  [3:0] vga_g,
    output reg  [3:0] vga_b
);

    // Színpaletta
    localparam [11:0] C_BLACK     = 12'h000;
    localparam [11:0] C_GRASS     = 12'h142;
    localparam [11:0] C_ASPHALT   = 12'h333;
    localparam [11:0] C_WHITE     = 12'hEEE;
    localparam [11:0] C_YELLOW_LN = 12'hEC2;
    localparam [11:0] C_BOX_BG    = 12'h111;
    localparam [11:0] C_RED_ON    = 12'hF11;
    localparam [11:0] C_RED_OFF   = 12'h400;
    localparam [11:0] C_YEL_ON    = 12'hFD0;
    localparam [11:0] C_YEL_OFF   = 12'h430;
    localparam [11:0] C_GRN_ON    = 12'h1E3;
    localparam [11:0] C_GRN_OFF   = 12'h031;
    localparam [11:0] C_CYAN      = 12'h2DE;

    // =========================================================================
    // 1. ÚTHÁLÓZAT ÉS SÁVELVÁLASZTÓK
    // =========================================================================
    wire on_ns_road = (pixel_x >= 10'd240) && (pixel_x < 10'd400);
    wire on_ew_road = (pixel_y >= 10'd190) && (pixel_y < 10'd290);
    wire on_road    = on_ns_road || on_ew_road;

    // Küls? útpadka szegélyek
    wire ns_border = ((pixel_x >= 10'd240 && pixel_x < 10'd243) ||
                      (pixel_x >= 10'd397 && pixel_x < 10'd400)) && !on_ew_road;
    wire ew_border = ((pixel_y >= 10'd190 && pixel_y < 10'd193) ||
                      (pixel_y >= 10'd287 && pixel_y < 10'd290)) && !on_ns_road;

    // É-D f?út középs? dupla záróvonal (X=318 és X=321) a zebrákon kívül
    wire ns_center_div = ((pixel_x == 10'd318) || (pixel_x == 10'd321)) &&
                         ((pixel_y < 10'd148) || (pixel_y >= 10'd332));

    // É-D sávválasztó vonalak (X=280 és X=360)
    wire ns_lane_solid = ((pixel_x >= 10'd279 && pixel_x <= 10'd280) ||
                          (pixel_x >= 10'd360 && pixel_x <= 10'd361)) &&
                         (((pixel_y >= 10'd90)  && (pixel_y < 10'd148)) ||
                          ((pixel_y >= 10'd332) && (pixel_y < 10'd390)));

    wire ns_lane_dash  = ((pixel_x >= 10'd279 && pixel_x <= 10'd280) ||
                          (pixel_x >= 10'd360 && pixel_x <= 10'd361)) &&
                         ((pixel_y < 10'd90) || (pixel_y >= 10'd390)) &&
                         (pixel_y[4] == 1'b0);

    // Ny-K mellékút felez?vonal (Y=239..240)
    wire ew_center_solid = (pixel_y >= 10'd239 && pixel_y <= 10'd240) &&
                           (((pixel_x >= 10'd140) && (pixel_x < 10'd198)) ||
                            ((pixel_x >= 10'd442) && (pixel_x < 10'd500)));

    wire ew_center_dash  = (pixel_y >= 10'd239 && pixel_y <= 10'd240) &&
                           ((pixel_x < 10'd140) || (pixel_x >= 10'd500)) &&
                           (pixel_x[4] == 1'b0);

    // =========================================================================
    // 2. NÉGY ZEBRA ÉS MEGÁLLÓVONALAK
    // =========================================================================
    wire zebra_north = (pixel_x >= 10'd246) && (pixel_x < 10'd394) &&
                       (pixel_y >= 10'd152) && (pixel_y < 10'd182) &&
                       (((pixel_x - 10'd246) % 10'd16) < 10'd8);

    wire zebra_south = (pixel_x >= 10'd246) && (pixel_x < 10'd394) &&
                       (pixel_y >= 10'd298) && (pixel_y < 10'd328) &&
                       (((pixel_x - 10'd246) % 10'd16) < 10'd8);

    wire zebra_west  = (pixel_x >= 10'd202) && (pixel_x < 10'd232) &&
                       (pixel_y >= 10'd196) && (pixel_y < 10'd284) &&
                       (((pixel_y - 10'd196) % 10'd16) < 10'd8);

    wire zebra_east  = (pixel_x >= 10'd408) && (pixel_x < 10'd438) &&
                       (pixel_y >= 10'd196) && (pixel_y < 10'd284) &&
                       (((pixel_y - 10'd196) % 10'd16) < 10'd8);

    wire stop_south = (pixel_x >= 10'd323 && pixel_x < 10'd395) && (pixel_y >= 10'd334 && pixel_y < 10'd338);
    wire stop_north = (pixel_x >= 10'd245 && pixel_x < 10'd317) && (pixel_y >= 10'd142 && pixel_y < 10'd146);
    wire stop_west  = (pixel_x >= 10'd192 && pixel_x < 10'd196) && (pixel_y >= 10'd242 && pixel_y < 10'd286);
    wire stop_east  = (pixel_x >= 10'd444 && pixel_x < 10'd448) && (pixel_y >= 10'd194 && pixel_y < 10'd238);

    // =========================================================================
    // 3. ÚTBURKOLATI IRÁNYNYILAK (Valódi HÁROMSZÖG nyílhegyekkel!)
    // =========================================================================
    // A) DÉLI ÁG:
    wire arr_s_in_v  = (pixel_x >= 10'd340 && pixel_x < 10'd343) && (pixel_y >= 10'd356 && pixel_y < 10'd384);
    wire arr_s_in_h  = (pixel_x >= 10'd331 && pixel_x < 10'd343) && (pixel_y >= 10'd356 && pixel_y < 10'd359);
    wire arr_s_in_pt = (pixel_x >= 10'd325 && pixel_x < 10'd331) &&
                       (pixel_y >= (10'd357 - (pixel_x - 10'd325))) &&
                       (pixel_y <= (10'd357 + (pixel_x - 10'd325)));

    wire arr_s_out_v  = (pixel_x >= 10'd377 && pixel_x < 10'd380) && (pixel_y >= 10'd351 && pixel_y < 10'd384);
    wire arr_s_out_up = (pixel_y >= 10'd345 && pixel_y < 10'd351) &&
                        (pixel_x >= (10'd378 - (pixel_y - 10'd345))) &&
                        (pixel_x <= (10'd379 + (pixel_y - 10'd345)));
    wire arr_s_out_r  = (pixel_x >= 10'd377 && pixel_x < 10'd389) && (pixel_y >= 10'd362 && pixel_y < 10'd365);
    wire arr_s_out_rp = (pixel_x >= 10'd389 && pixel_x < 10'd395) &&
                        (pixel_y >= (10'd363 - (10'd394 - pixel_x))) &&
                        (pixel_y <= (10'd363 + (10'd394 - pixel_x)));

    // B) ÉSZAKI ÁG:
    wire arr_n_in_v  = (pixel_x >= 10'd297 && pixel_x < 10'd300) && (pixel_y >= 10'd96 && pixel_y < 10'd124);
    wire arr_n_in_h  = (pixel_x >= 10'd297 && pixel_x < 10'd309) && (pixel_y >= 10'd121 && pixel_y < 10'd124);
    wire arr_n_in_pt = (pixel_x >= 10'd309 && pixel_x < 10'd315) &&
                       (pixel_y >= (10'd122 - (10'd314 - pixel_x))) &&
                       (pixel_y <= (10'd122 + (10'd314 - pixel_x)));

    wire arr_n_out_v  = (pixel_x >= 10'd260 && pixel_x < 10'd263) && (pixel_y >= 10'd96 && pixel_y < 10'd129);
    wire arr_n_out_dn = (pixel_y >= 10'd129 && pixel_y < 10'd135) &&
                        (pixel_x >= (10'd261 - (10'd134 - pixel_y))) &&
                        (pixel_x <= (10'd262 + (10'd134 - pixel_y)));
    wire arr_n_out_r  = (pixel_x >= 10'd251 && pixel_x < 10'd263) && (pixel_y >= 10'd115 && pixel_y < 10'd118);
    wire arr_n_out_rp = (pixel_x >= 10'd245 && pixel_x < 10'd251) &&
                        (pixel_y >= (10'd116 - (pixel_x - 10'd245))) &&
                        (pixel_y <= (10'd116 + (pixel_x - 10'd245)));

    // C) NYUGATI ÁG:
    wire arr_w_h  = (pixel_x >= 10'd146 && pixel_x < 10'd180) && (pixel_y >= 10'd263 && pixel_y < 10'd266);
    wire arr_w_ep = (pixel_x >= 10'd180 && pixel_x < 10'd186) &&
                    (pixel_y >= (10'd264 - (10'd185 - pixel_x))) &&
                    (pixel_y <= (10'd264 + (10'd185 - pixel_x)));
    wire arr_w_v  = (pixel_x >= 10'd164 && pixel_x < 10'd167) && (pixel_y >= 10'd253 && pixel_y < 10'd276);
    wire arr_w_up = (pixel_y >= 10'd247 && pixel_y < 10'd253) &&
                    (pixel_x >= (10'd165 - (pixel_y - 10'd247))) &&
                    (pixel_x <= (10'd166 + (pixel_y - 10'd247)));
    wire arr_w_dn = (pixel_y >= 10'd276 && pixel_y < 10'd282) &&
                    (pixel_x >= (10'd165 - (10'd281 - pixel_y))) &&
                    (pixel_x <= (10'd166 + (10'd281 - pixel_y)));

    // D) KELETI ÁG:
    wire arr_e_h  = (pixel_x >= 10'd460 && pixel_x < 10'd494) && (pixel_y >= 10'd214 && pixel_y < 10'd217);
    wire arr_e_wp = (pixel_x >= 10'd454 && pixel_x < 10'd460) &&
                    (pixel_y >= (10'd215 - (pixel_x - 10'd454))) &&
                    (pixel_y <= (10'd215 + (pixel_x - 10'd454)));
    wire arr_e_v  = (pixel_x >= 10'd473 && pixel_x < 10'd476) && (pixel_y >= 10'd204 && pixel_y < 10'd227);
    wire arr_e_up = (pixel_y >= 10'd198 && pixel_y < 10'd204) &&
                    (pixel_x >= (10'd474 - (pixel_y - 10'd198))) &&
                    (pixel_x <= (10'd475 + (pixel_y - 10'd198)));
    wire arr_e_dn = (pixel_y >= 10'd227 && pixel_y < 10'd233) &&
                    (pixel_x >= (10'd474 - (10'd232 - pixel_y))) &&
                    (pixel_x <= (10'd475 + (10'd232 - pixel_y)));

    wire on_arrows = arr_s_in_v || arr_s_in_h || arr_s_in_pt ||
                     arr_s_out_v || arr_s_out_up || arr_s_out_r || arr_s_out_rp ||
                     arr_n_in_v || arr_n_in_h || arr_n_in_pt ||
                     arr_n_out_v || arr_n_out_dn || arr_n_out_r || arr_n_out_rp ||
                     arr_w_h || arr_w_ep || arr_w_v || arr_w_up || arr_w_dn ||
                     arr_e_h || arr_e_wp || arr_e_v || arr_e_up || arr_e_dn;

    // =========================================================================
    // 4. JELZ?LÁMPÁK
    // =========================================================================
    wire s_in_box = (pixel_x >= 408 && pixel_x < 422 && pixel_y >= 338 && pixel_y < 380);
    wire s_in_r   = (pixel_x >= 411 && pixel_x < 419 && pixel_y >= 342 && pixel_y < 350);
    wire s_in_y   = (pixel_x >= 411 && pixel_x < 419 && pixel_y >= 355 && pixel_y < 363);
    wire s_in_g   = (pixel_x >= 411 && pixel_x < 419 && pixel_y >= 368 && pixel_y < 376);

    wire s_out_box = (pixel_x >= 426 && pixel_x < 440 && pixel_y >= 338 && pixel_y < 380);
    wire s_out_r   = (pixel_x >= 429 && pixel_x < 437 && pixel_y >= 342 && pixel_y < 350);
    wire s_out_y   = (pixel_x >= 429 && pixel_x < 437 && pixel_y >= 355 && pixel_y < 363);
    wire s_out_g   = (pixel_x >= 429 && pixel_x < 437 && pixel_y >= 368 && pixel_y < 376);
    wire s_yld_box = (pixel_x >= 442 && pixel_x < 456 && pixel_y >= 364 && pixel_y < 380);
    wire s_yld_lmp = (pixel_x >= 445 && pixel_x < 453 && pixel_y >= 368 && pixel_y < 376);

    wire n_in_box = (pixel_x >= 218 && pixel_x < 232 && pixel_y >= 100 && pixel_y < 142);
    wire n_in_r   = (pixel_x >= 221 && pixel_x < 229 && pixel_y >= 104 && pixel_y < 112);
    wire n_in_y   = (pixel_x >= 221 && pixel_x < 229 && pixel_y >= 117 && pixel_y < 125);
    wire n_in_g   = (pixel_x >= 221 && pixel_x < 229 && pixel_y >= 130 && pixel_y < 138);

    wire n_out_box = (pixel_x >= 200 && pixel_x < 214 && pixel_y >= 100 && pixel_y < 142);
    wire n_out_r   = (pixel_x >= 203 && pixel_x < 211 && pixel_y >= 104 && pixel_y < 112);
    wire n_out_y   = (pixel_x >= 203 && pixel_x < 211 && pixel_y >= 117 && pixel_y < 125);
    wire n_out_g   = (pixel_x >= 203 && pixel_x < 211 && pixel_y >= 130 && pixel_y < 138);
    wire n_yld_box = (pixel_x >= 184 && pixel_x < 198 && pixel_y >= 126 && pixel_y < 142);
    wire n_yld_lmp = (pixel_x >= 187 && pixel_x < 195 && pixel_y >= 130 && pixel_y < 138);

    wire w_box     = (pixel_x >= 176 && pixel_x < 190 && pixel_y >= 298 && pixel_y < 340);
    wire w_r       = (pixel_x >= 179 && pixel_x < 187 && pixel_y >= 302 && pixel_y < 310);
    wire w_y       = (pixel_x >= 179 && pixel_x < 187 && pixel_y >= 315 && pixel_y < 323);
    wire w_g       = (pixel_x >= 179 && pixel_x < 187 && pixel_y >= 328 && pixel_y < 336);
    wire w_aux_box = (pixel_x >= 192 && pixel_x < 206 && pixel_y >= 310 && pixel_y < 340);
    wire w_aux_y   = (pixel_x >= 195 && pixel_x < 203 && pixel_y >= 314 && pixel_y < 322);
    wire w_aux_rg  = (pixel_x >= 195 && pixel_x < 203 && pixel_y >= 328 && pixel_y < 336);

    wire e_box     = (pixel_x >= 450 && pixel_x < 464 && pixel_y >= 140 && pixel_y < 182);
    wire e_r       = (pixel_x >= 453 && pixel_x < 461 && pixel_y >= 144 && pixel_y < 152);
    wire e_y       = (pixel_x >= 453 && pixel_x < 461 && pixel_y >= 157 && pixel_y < 165);
    wire e_g       = (pixel_x >= 453 && pixel_x < 461 && pixel_y >= 170 && pixel_y < 178);
    wire e_aux_box = (pixel_x >= 466 && pixel_x < 480 && pixel_y >= 152 && pixel_y < 182);
    wire e_aux_y   = (pixel_x >= 469 && pixel_x < 477 && pixel_y >= 156 && pixel_y < 164);
    wire e_aux_rg  = (pixel_x >= 469 && pixel_x < 477 && pixel_y >= 170 && pixel_y < 178);

    wire pw_box = (pixel_x >= 211 && pixel_x < 223 && pixel_y >= 160 && pixel_y < 186);
    wire pw_r   = (pixel_x >= 213 && pixel_x < 221 && pixel_y >= 163 && pixel_y < 171);
    wire pw_g   = (pixel_x >= 213 && pixel_x < 221 && pixel_y >= 175 && pixel_y < 183);

    wire pe_box = (pixel_x >= 417 && pixel_x < 429 && pixel_y >= 294 && pixel_y < 320);
    wire pe_r   = (pixel_x >= 419 && pixel_x < 427 && pixel_y >= 297 && pixel_y < 305);
    wire pe_g   = (pixel_x >= 419 && pixel_x < 427 && pixel_y >= 309 && pixel_y < 317);

    wire ps_box = (pixel_x >= 224 && pixel_x < 236 && pixel_y >= 300 && pixel_y < 326);
    wire ps_r   = (pixel_x >= 226 && pixel_x < 234 && pixel_y >= 303 && pixel_y < 311);
    wire ps_g   = (pixel_x >= 226 && pixel_x < 234 && pixel_y >= 315 && pixel_y < 323);

    wire pn_box = (pixel_x >= 404 && pixel_x < 416 && pixel_y >= 154 && pixel_y < 180);
    wire pn_r   = (pixel_x >= 406 && pixel_x < 414 && pixel_y >= 157 && pixel_y < 165);
    wire pn_g   = (pixel_x >= 406 && pixel_x < 414 && pixel_y >= 169 && pixel_y < 177);

    // =========================================================================
    // 5. BAL FELS? SAROK: AUTÓS VISSZASZÁMLÁLÓ + FÁZIS JELZ?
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
            seg_a = segs[0] && (px >= x0+3  && px < x0+21) && (py >= y0    && py < y0+4);
            seg_b = segs[1] && (px >= x0+20 && px < x0+24) && (py >= y0+3  && py < y0+20);
            seg_c = segs[2] && (px >= x0+20 && px < x0+24) && (py >= y0+24 && py < y0+41);
            seg_d = segs[3] && (px >= x0+3  && px < x0+21) && (py >= y0+40 && py < y0+44);
            seg_e = segs[4] && (px >= x0    && px < x0+4)  && (py >= y0+24 && py < y0+41);
            seg_f = segs[5] && (px >= x0    && px < x0+4)  && (py >= y0+3  && py < y0+20);
            seg_g = segs[6] && (px >= x0+3  && px < x0+21) && (py >= y0+20 && py < y0+24);
            is_digit_pixel = seg_a || seg_b || seg_c || seg_d || seg_e || seg_f || seg_g;
        end
    endfunction

    wire hud_box  = (pixel_x >= 10'd18 && pixel_x < 10'd102 && pixel_y >= 10'd18 && pixel_y < 10'd94);
    wire digit_10 = is_digit_pixel(pixel_x, pixel_y, 10'd28, 10'd26, decode_7seg(tens));
    wire digit_1  = is_digit_pixel(pixel_x, pixel_y, 10'd62, 10'd26, decode_7seg(ones));

    wire ph1_bar = (pixel_x >= 28 && pixel_x < 40 && pixel_y >= 78 && pixel_y < 85);
    wire ph2_bar = (pixel_x >= 44 && pixel_x < 56 && pixel_y >= 78 && pixel_y < 85);
    wire ph3_bar = (pixel_x >= 60 && pixel_x < 72 && pixel_y >= 78 && pixel_y < 85);
    wire ph4_bar = (pixel_x >= 76 && pixel_x < 88 && pixel_y >= 78 && pixel_y < 85);

    // =========================================================================
    // 6. PIXEL SZÍN KIVÁLASZTÁSA
    // =========================================================================
    reg [11:0] rgb;

    always @(*) begin
        if (!video_on) begin
            rgb = C_BLACK;
        end else if (digit_10 || digit_1) begin
            rgb = C_CYAN;
        end else if (ph1_bar) begin
            rgb = (phase_num == 3'd1) ? C_GRN_ON : 12'h222;
        end else if (ph2_bar) begin
            rgb = (phase_num == 3'd2) ? C_GRN_ON : 12'h222;
        end else if (ph3_bar) begin
            rgb = (phase_num == 3'd3) ? C_GRN_ON : 12'h222;
        end else if (ph4_bar) begin
            rgb = (phase_num == 3'd4) ? C_GRN_ON : 12'h222;
        end else if (hud_box) begin
            rgb = C_BOX_BG;

        // --- F?út bels? (balra) lámpák ---
        end else if (s_in_r || n_in_r) begin
            rgb = main_inner_light[2] ? C_RED_ON : C_RED_OFF;
        end else if (s_in_y || n_in_y) begin
            rgb = main_inner_light[1] ? C_YEL_ON : C_YEL_OFF;
        end else if (s_in_g || n_in_g) begin
            rgb = main_inner_light[0] ? C_GRN_ON : C_GRN_OFF;

        // --- F?út küls? (egyenes+jobbra) lámpák + Sárga els?bbségadás ---
        end else if (s_out_r || n_out_r) begin
            rgb = main_outer_light[2] ? C_RED_ON : C_RED_OFF;
        end else if (s_out_y || n_out_y) begin
            rgb = main_outer_light[1] ? C_YEL_ON : C_YEL_OFF;
        end else if (s_out_g || n_out_g) begin
            rgb = main_outer_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (s_yld_lmp || n_yld_lmp) begin
            rgb = main_yield_yel ? C_YEL_ON : C_YEL_OFF;

        // --- Nyugati mellékút lámpái ---
        end else if (w_r) begin
            rgb = west_light[2] ? C_RED_ON : C_RED_OFF;
        end else if (w_y) begin
            rgb = west_light[1] ? C_YEL_ON : C_YEL_OFF;
        end else if (w_g) begin
            rgb = west_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (w_aux_y) begin
            rgb = west_yield_yel ? C_YEL_ON : C_YEL_OFF;
        end else if (w_aux_rg) begin
            rgb = west_right_grn ? C_GRN_ON : C_GRN_OFF;

        // --- Keleti mellékút lámpái ---
        end else if (e_r) begin
            rgb = east_light[2] ? C_RED_ON : C_RED_OFF;
        end else if (e_y) begin
            rgb = east_light[1] ? C_YEL_ON : C_YEL_OFF;
        end else if (e_g) begin
            rgb = east_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (e_aux_y) begin
            rgb = east_yield_yel ? C_YEL_ON : C_YEL_OFF;
        end else if (e_aux_rg) begin
            rgb = east_right_grn ? C_GRN_ON : C_GRN_OFF;

        // --- Gyalogos lámpák ---
        end else if (pw_r) begin
            rgb = ped_west_light[1] ? C_RED_ON : C_RED_OFF;
        end else if (pw_g) begin
            rgb = ped_west_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (pe_r) begin
            rgb = ped_east_light[1] ? C_RED_ON : C_RED_OFF;
        end else if (pe_g) begin
            rgb = ped_east_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (ps_r) begin
            rgb = ped_south_light[1] ? C_RED_ON : C_RED_OFF;
        end else if (ps_g) begin
            rgb = ped_south_light[0] ? C_GRN_ON : C_GRN_OFF;
        end else if (pn_r) begin
            rgb = ped_north_light[1] ? C_RED_ON : C_RED_OFF;
        end else if (pn_g) begin
            rgb = ped_north_light[0] ? C_GRN_ON : C_GRN_OFF;

        // --- Lámpatest dobozok ---
        end else if (s_in_box || s_out_box || s_yld_box ||
                     n_in_box || n_out_box || n_yld_box ||
                     w_box || w_aux_box || e_box || e_aux_box ||
                     pw_box || pe_box || ps_box || pn_box) begin
            rgb = C_BOX_BG;

        // --- Útburkolati jelek és aszfalt ---
        end else if (ns_center_div) begin
            rgb = C_YELLOW_LN;
        end else if (ns_border || ew_border || ns_lane_solid || ns_lane_dash ||
                     ew_center_solid || ew_center_dash ||
                     zebra_north || zebra_south || zebra_west || zebra_east ||
                     stop_north || stop_south || stop_west || stop_east || on_arrows) begin
            rgb = C_WHITE;
        end else if (on_road) begin
            rgb = C_ASPHALT;
        end else begin
            rgb = C_GRASS;
        end

        vga_r = rgb[11:8];
        vga_g = rgb[7:4];
        vga_b = rgb[3:0];
    end

endmodule