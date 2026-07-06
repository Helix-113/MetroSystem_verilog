`timescale 1ns/1ps

module tb_metro_system;
    reg clk, reset;
    reg [3:0] manager_id;
    reg [2:0] user_id;
    reg manager_btn, user_btn, charge_btn, exit_btn;

    wire [3:0] an;
    wire [7:0] seg;
    wire led_manager, led_user;
    wire [7:0] led;
    wire buzz;
    wire lcd_rs, lcd_rw, lcd_e;
    wire [7:0] lcd_data;

    metro_system dut(
        .clk(clk),
        .reset(reset),
        .manager_id(manager_id),
        .user_id(user_id),
        .manager_btn(manager_btn),
        .user_btn(user_btn),
        .charge_btn(charge_btn),
        .exit_btn(exit_btn),
        .an(an),
        .seg(seg),
        .led_manager(led_manager),
        .led_user(led_user),
        .led(led),
        .buzz(buzz),
        .lcd_rs(lcd_rs),
        .lcd_rw(lcd_rw),
        .lcd_e(lcd_e),
        .lcd_data(lcd_data)
    );

    always #5 clk = ~clk;

    integer fin, fout;
    integer r;
    integer cycles;
    integer line;

   
    initial begin
        clk = 0;
        reset = 1;

        manager_id  = 0;
        user_id     = 0;
        manager_btn = 0;
        user_btn    = 0;
        charge_btn  = 0;
        exit_btn    = 0;

        line = 0;

        #50 reset = 0;

        fin  = $fopen("inputs.txt", "r");
        fout = $fopen("output.txt", "w");

        if (fin == 0) begin
            $display("ERROR: Cannot open inputs.txt");
            $finish;
        end

        $display("Starting simulation...");

        while (!$feof(fin)) begin
            line = line + 1;

            r = $fscanf(fin, "%d %d %d %d %d %d %d\n",
                        manager_id,
                        user_id,
                        manager_btn,
                        user_btn,
                        charge_btn,
                        exit_btn,
                        cycles);

            if (r != 7) begin
                $display("Skipping invalid line %0d", line);
            end else begin
                repeat(cycles) @(posedge clk);

                $fwrite(fout,
                    "Line %0d: an=%b seg=%b led=%b buzz=%b lcd_data=%h\n",
                    line, an, seg, led, buzz, lcd_data
                );
            end
        end

        $display("Simulation finished.");
        $fclose(fin);
        $fclose(fout);
        $finish;
    end
endmodule
