`timescale 1ns / 1ps

module audio_beeper (
    input  wire clk,          // 100 MHz-es órajel
    input  wire rst,          // Szinkron reset
    input  wire enable_sound, // SW[1] némító kapcsoló (1 = hang engedélyezve)
    input  wire ped_green,    // 1, ha a gyalogosoknak zöld a lámpa
    output wire aud_pwm,      // PWM hangkimenet (A11 láb)
    output wire aud_sd        // Audio er?sít? engedélyezés (D12 láb, 1 = bekapcsolva)
);

    // 1 kHz-es hangfrekvencia: 100 MHz / (2 * 50 000) = 1000 Hz
    localparam integer TONE_HALF_PERIOD = 50_000 - 1;
    // Szaggatás üteme (0.5 másodperc be, 0.5 másodperc ki): 50 000 000 ciklus
    localparam integer BEEP_HALF_PERIOD = 50_000_000 - 1;

    reg [15:0] tone_cnt;
    reg        tone_wave;

    reg [25:0] beep_cnt;
    reg        beep_gate;

    always @(posedge clk) begin
        if (rst) begin
            tone_cnt  <= 16'd0;
            tone_wave <= 1'b0;
            beep_cnt  <= 26'd0;
            beep_gate <= 1'b0;
        end else begin
            // 1 kHz-es hanghullám generálása
            if (tone_cnt >= TONE_HALF_PERIOD) begin
                tone_cnt  <= 16'd0;
                tone_wave <= ~tone_wave;
            end else begin
                tone_cnt <= tone_cnt + 16'd1;
            end

            // Szaggató ütem (csip-csip) generálása
            if (beep_cnt >= BEEP_HALF_PERIOD) begin
                beep_cnt  <= 26'd0;
                beep_gate <= ~beep_gate;
            end else begin
                beep_cnt <= beep_cnt + 26'd1;
            end
        end
    end

    // Csak akkor engedélyezzük az er?sít?t és a jelet, ha gyalogos zöld van ÉS nincs némítva
    wire active = enable_sound && ped_green;

    assign aud_sd  = active;
    assign aud_pwm = (active && beep_gate) ? tone_wave : 1'b0;

endmodule