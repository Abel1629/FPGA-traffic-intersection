`timescale 1ns / 1ps

module vga_sync (
    input  wire       clk,       // 100 MHz-es f? órajel
    input  wire       rst,       // Szinkron reset
    output wire       hsync,     // Vízszintes szinkronjel (VGA_HS)
    output wire       vsync,     // Függ?leges szinkronjel (VGA_VS)
    output wire       video_on,  // 1, ha a látható 640x480-as területen belül vagyunk
    output wire [9:0] pixel_x,   // Aktuális X koordináta (0..639)
    output wire [9:0] pixel_y    // Aktuális Y koordináta (0..479)
);

    // 640x480 @ 60 Hz szabványos VGA id?zítési paraméterek (25 MHz-es pixelórajelhez)
    localparam H_DISPLAY = 640; // Látható képszélesség
    localparam H_FP      = 16;  // Front porch (jobb oldali szegély)
    localparam H_SYNC    = 96;  // Szinkron impulzus hossza
    localparam H_BP      = 48;  // Back porch (bal oldali szegély)
    localparam H_TOTAL   = 800; // Teljes sorhossz (640 + 16 + 96 + 48)

    localparam V_DISPLAY = 480; // Látható képmagasság
    localparam V_FP      = 10;  // Front porch (alsó szegély)
    localparam V_SYNC    = 2;   // Szinkron impulzus hossza
    localparam V_BP      = 33;  // Back porch (fels? szegély)
    localparam V_TOTAL   = 525; // Teljes képmagasság sorokban (480 + 10 + 2 + 33)

    // 25 MHz-es pixel engedélyez? jel el?állítása a 100 MHz-b?l (4-gyel osztás)
    reg [1:0] clk_div_25;
    always @(posedge clk) begin
        if (rst)
            clk_div_25 <= 2'd0;
        else
            clk_div_25 <= clk_div_25 + 2'd1;
    end
    wire pix_tick = (clk_div_25 == 2'd0);

    // Vízszintes és függ?leges számlálók
    reg [9:0] h_count;
    reg [9:0] v_count;

    always @(posedge clk) begin
        if (rst) begin
            h_count <= 10'd0;
            v_count <= 10'd0;
        end else if (pix_tick) begin
            if (h_count == H_TOTAL - 1) begin
                h_count <= 10'd0;
                if (v_count == V_TOTAL - 1)
                    v_count <= 10'd0;
                else
                    v_count <= v_count + 10'd1;
            end else begin
                h_count <= h_count + 10'd1;
            end
        end
    end

    // Szinkronjelek generálása (640x480-nál negatív polaritásúak!)
    assign hsync = ~((h_count >= (H_DISPLAY + H_FP)) &&
                     (h_count <  (H_DISPLAY + H_FP + H_SYNC)));

    assign vsync = ~((v_count >= (V_DISPLAY + V_FP)) &&
                     (v_count <  (V_DISPLAY + V_FP + V_SYNC)));

    // Látható képerny?-terület jelzése és koordináták kiadása
    assign video_on = (h_count < H_DISPLAY) && (v_count < V_DISPLAY);
    assign pixel_x  = h_count;
    assign pixel_y  = v_count;

endmodule