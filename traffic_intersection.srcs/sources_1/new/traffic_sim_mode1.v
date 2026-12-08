`timescale 1ns / 1ps

module traffic_sim_mode1 (
    input  wire        clk,
    input  wire        rst,
    input  wire        frame_tick,   // 60 Hz-es képkocka impulzus
    input  wire        fast_mode,    // SW[3]: gyorsított mozgás teszteléshez
    input  wire [2:0]  car_light,    // [2]=Piros, [1]=Sárga, [0]=Zöld
    input  wire [2:0]  fsm_state,    // 1. mód FSM állapota (3 = S_PED_GREEN, 5 = S_NIGHT_IDLE)
    input  wire [5:0]  display_sec,  // Hátralév? másodperc (hogy tudjuk, villog-e már a zöld)
    // 3 autó Y koordinátája (el?jeles 11-bites, hogy a képerny?n kívül is szépen mozogjanak)
    output reg signed [10:0] car0_y,
    output reg signed [10:0] car1_y,
    output reg signed [10:0] car2_y,
    // 4 gyalogos X koordinátája
    output reg signed [10:0] ped0_x, // Balról jobbra (elöl)
    output reg signed [10:0] ped1_x, // Balról jobbra (hátul)
    output reg signed [10:0] ped2_x, // Jobbról balra (elöl)
    output reg signed [10:0] ped3_x  // Jobbról balra (hátul)
);

    // Állapot konstansok a traffic_fsm_mode1-b?l
    localparam [2:0] S_PED_GREEN  = 3'd3;
    localparam [2:0] S_NIGHT_IDLE = 3'd5;

    // Gyalogos csak akkor léphet le a járdáról, ha S_PED_GREEN van ÉS még nem villog (> 3 mp)
    wire ped_can_start = (fsm_state == S_PED_GREEN) && (display_sec > 6'd3);

    // Autók áthaladhatnak, ha Zöld a lámpa VAGY éjszakai villogó sárga alapállapot van
    wire car_can_pass  = (car_light == 3'b001) || (fsm_state == S_NIGHT_IDLE);

    // Sebességek pixel / képkocka mértékegységben
    wire signed [10:0] car_speed = fast_mode ? 11'sd4 : 11'sd2;
    wire signed [10:0] ped_speed = fast_mode ? 11'sd3 : 11'sd1;

    // Segédfüggvény: szabad-e el?rehaladnia egy autónak (piros lámpa + el?tte lév? autók ellen?rzése)
    function can_car_move;
        input signed [10:0] my_y;
        input signed [10:0] other_a_y;
        input signed [10:0] other_b_y;
        input               pass_ok;
        reg stop_at_line;
        reg blocked_by_a;
        reg blocked_by_b;
        begin
            // Megállóvonal Y=288-nál van; az autó eleje (my_y) Y=290..295 között áll meg,
            // ha nem haladhat át. Ha már átlépte a vonalat (my_y < 288), továbbhalad!
            stop_at_line = (!pass_ok) && (my_y >= 11'sd288) && (my_y <= 11'sd295);

            // Követési távolság: autó hossza (46 px) + 18 px hézag = 64 px
            blocked_by_a = (other_a_y < my_y) && ((my_y - other_a_y) < 11'sd64);
            blocked_by_b = (other_b_y < my_y) && ((my_y - other_b_y) < 11'sd64);

            can_car_move = !(stop_at_line || blocked_by_a || blocked_by_b);
        end
    endfunction

    // Segédfüggvény: újrainduló autó biztonságos belépési pozíciója alul (hogy ne jelenjen meg másik autón)
    function signed [10:0] respawn_car_y;
        input signed [10:0] other_a_y;
        input signed [10:0] other_b_y;
        reg signed [10:0] lowest_y;
        begin
            lowest_y = (other_a_y > other_b_y) ? other_a_y : other_b_y;
            if (lowest_y > 11'sd440)
                respawn_car_y = lowest_y + 11'sd85;
            else
                respawn_car_y = 11'sd510;
        end
    endfunction

    // Segédfüggvény: balról jobbra haladó gyalogos mozgási engedélye
    function can_ped_lr_move;
        input signed [10:0] my_x;
        input signed [10:0] front_x;
        input               has_front;
        input               start_ok;
        reg at_curb_waiting;
        reg blocked_front;
        begin
            // A zebra bal széle X=240; a járda széle X=226. Ha itt van és nem indulhat, megáll.
            at_curb_waiting = (!start_ok) && (my_x >= 11'sd222) && (my_x <= 11'sd228);
            // Sorban állás a járdán (24 px követési távolság)
            blocked_front   = has_front && (front_x > my_x) && ((front_x - my_x) < 11'sd24);
            can_ped_lr_move = !(at_curb_waiting || blocked_front);
        end
    endfunction

    // Segédfüggvény: jobbról balra haladó gyalogos mozgási engedélye
    function can_ped_rl_move;
        input signed [10:0] my_x;
        input signed [10:0] front_x;
        input               has_front;
        input               start_ok;
        reg at_curb_waiting;
        reg blocked_front;
        begin
            // A zebra jobb széle X=400; a járda széle X=414. Ha itt van és nem indulhat, megáll.
            at_curb_waiting = (!start_ok) && (my_x >= 11'sd412) && (my_x <= 11'sd418);
            // Sorban állás a járdán
            blocked_front   = has_front && (front_x < my_x) && ((my_x - front_x) < 11'sd24);
            can_ped_rl_move = !(at_curb_waiting || blocked_front);
        end
    endfunction

    always @(posedge clk) begin
        if (rst) begin
            // Kezd?pozíciók: 3 autó szép térközzel az úton
            car0_y <= 11'sd330;
            car1_y <= 11'sd430;
            car2_y <= 11'sd530;
            // Kezd?pozíciók: 4 gyalogos (2 balról, 2 jobbról sétál a zebra felé)
            ped0_x <= 11'sd140;
            ped1_x <= 11'sd60;
            ped2_x <= 11'sd500;
            ped3_x <= 11'sd580;
        end else if (frame_tick) begin
            // --- 3 AUTÓ MOZGATÁSA ---
            if (car0_y < -11'sd55)
                car0_y <= respawn_car_y(car1_y, car2_y);
            else if (can_car_move(car0_y, car1_y, car2_y, car_can_pass))
                car0_y <= car0_y - car_speed;

            if (car1_y < -11'sd55)
                car1_y <= respawn_car_y(car0_y, car2_y);
            else if (can_car_move(car1_y, car0_y, car2_y, car_can_pass))
                car1_y <= car1_y - car_speed;

            if (car2_y < -11'sd55)
                car2_y <= respawn_car_y(car0_y, car1_y);
            else if (can_car_move(car2_y, car0_y, car1_y, car_can_pass))
                car2_y <= car2_y - car_speed;

            // --- 4 GYALOGOS MOZGATÁSA ---
            // Balról jobbra haladó pár (ped0 és ped1)
            if (ped0_x > 11'sd655)
                ped0_x <= -11'sd20;
            else if (can_ped_lr_move(ped0_x, ped1_x, (ped1_x > ped0_x), ped_can_start))
                ped0_x <= ped0_x + ped_speed;

            if (ped1_x > 11'sd655)
                ped1_x <= -11'sd20;
            else if (can_ped_lr_move(ped1_x, ped0_x, (ped0_x > ped1_x), ped_can_start))
                ped1_x <= ped1_x + ped_speed;

            // Jobbról balra haladó pár (ped2 és ped3)
            if (ped2_x < -11'sd20)
                ped2_x <= 11'sd655;
            else if (can_ped_rl_move(ped2_x, ped3_x, (ped3_x < ped2_x), ped_can_start))
                ped2_x <= ped2_x - ped_speed;

            if (ped3_x < -11'sd20)
                ped3_x <= 11'sd655;
            else if (can_ped_rl_move(ped3_x, ped2_x, (ped2_x < ped3_x), ped_can_start))
                ped3_x <= ped3_x - ped_speed;
        end
    end

endmodule