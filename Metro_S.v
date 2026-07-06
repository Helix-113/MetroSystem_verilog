// Metro System - HeliaBagheri, AbolfazlShirafkan  (fixed version)

module clock_manager(
    input  wire clk,
    input  wire rst,
    output reg  one_sec_pulse,
    output reg  refresh_pulse
);

    reg [25:0] counter_1s;
    reg [15:0] counter_ref;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            counter_1s    <= 0;
            counter_ref   <= 0;
            one_sec_pulse <= 0;
            refresh_pulse <= 0;
        end else begin
            one_sec_pulse  <= 0;
            refresh_pulse  <= 0;

            if (counter_1s == 26'd39_999_999) begin
                counter_1s    <= 0;
                one_sec_pulse <= 1;
            end else
                counter_1s <= counter_1s + 1;

            if (counter_ref == 16'd39_999) begin
                counter_ref   <= 0;
                refresh_pulse <= 1;
            end else
                counter_ref <= counter_ref + 1;
        end
    end

endmodule
/////////////
module debouncer(
    input  wire clk,
    input  wire btn_in,
    output reg  btn_out
);

    reg [2:0] sync;

    always @(posedge clk) begin
        sync <= {sync[1:0], btn_in};

        if (sync == 3'b111)
            btn_out <= 1'b1;
        else if (sync == 3'b000)
            btn_out <= 1'b0;
    end

endmodule
/////////////
module simple_ram(
    input  wire       clk,
    input  wire       rst_all,
    input  wire       we,
    input  wire [2:0] addr,
    input  wire [3:0] data_in,
    output reg  [3:0] data_out
);

    reg [3:0] memory [0:7];
    integer i;

    always @(posedge clk) begin
        if (rst_all) begin
            for (i = 0; i < 8; i = i + 1)
                memory[i] <= 4'd0;
            data_out <= 4'd0;
        end else begin
            if (we)
                memory[addr] <= data_in;

            data_out <= memory[addr];
        end
    end

endmodule
////////////!
module metro_core_bidirectional (
    input  wire clk,
    input  wire rst,
    input  wire enable_count,
    output reg  [4:0] timer,
    output reg  [2:0] station
);

    reg direction;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            timer     <= 0;
            direction <= 0;
        end else if (enable_count) begin
            if (!direction) begin
                if (timer == 5'd24)
                    direction <= 1;
                else
                    timer <= timer + 1;
            end else begin
                if (timer == 0)
                    direction <= 0;
                else
                    timer <= timer - 1;
            end
        end
    end

    always @(*) begin
        if (timer < 6)       station = 0;
        else if (timer <12)  station = 1;
        else if (timer <18)  station = 2;
        else if (timer <24)  station = 3;
        else                 station = 4;
    end

endmodule
///////////////
module segment_mux(
    input  wire clk,
    input  wire rst,
    input  wire refresh_pulse,
    input  wire [4:0] timer_val,
    input  wire [3:0] balance,
    output reg  [3:0] seg_sel,
    output reg  [7:0] seg_data
);

    reg [1:0] scan;
    reg [3:0] digit;

    always @(posedge clk or posedge rst) begin
        if (rst)
            scan <= 0;
        else if (refresh_pulse)
            scan <= scan + 1;
    end

    function [7:0] seg_code;
        input [3:0] n;
        begin
            case(n)
                0: seg_code=8'b00111111;
                1: seg_code=8'b00000110;
                2: seg_code=8'b01011011;
                3: seg_code=8'b01001111;
                4: seg_code=8'b01100110;
                5: seg_code=8'b01101101;
                6: seg_code=8'b01111101;
                7: seg_code=8'b00000111;
                8: seg_code=8'b01111111;
                9: seg_code=8'b01101111;
                default: seg_code=8'b00000000;
            endcase
        end
    endfunction

    reg [3:0] timer_tens, timer_units;
    reg [3:0] balance_tens, balance_units;

    always @(*) begin
        if (timer_val >= 20) begin
            timer_tens  = 2;
            timer_units = timer_val - 20;
        end else if (timer_val >= 10) begin
            timer_tens  = 1;
            timer_units = timer_val - 10;
        end else begin
            timer_tens  = 0;
            timer_units = timer_val;
        end

        if (balance >= 10) begin
            balance_tens  = 1;
            balance_units = balance - 10;
        end else begin
            balance_tens  = 0;
            balance_units = balance;
        end
    end

    always @(*) begin
        case(scan)
            2'd0: begin seg_sel=4'b1110; digit = timer_units;   end
            2'd1: begin seg_sel=4'b1101; digit = timer_tens;    end
            2'd2: begin seg_sel=4'b1011; digit = balance_units; end
            2'd3: begin seg_sel=4'b0111; digit = balance_tens;  end
        endcase
        seg_data = seg_code(digit);
    end

endmodule
////////////
module metro_fsm(
    input  wire       clk,
    input  wire       reset,
    input  wire       board_btn,
    input  wire       exit_btn,
    input  wire       low_balance_error,
    input  wire [2:0] station_now,
    output reg        done,
    output reg        error,
    output reg  [2:0] stations_travelled
);

    // Replaced typedef enum (SystemVerilog) with localparam (Verilog)
    localparam [2:0]
        IDLE     = 3'd0,
        BOARDING = 3'd1,
        MOVING   = 3'd2,
        RETURN_S = 3'd3,
        EXIT_S   = 3'd4,
        ERROR_S  = 3'd5;

    reg [2:0] state, next_state;
    reg [2:0] start_station;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state         <= IDLE;
            start_station <= 0;
        end else begin
            state <= next_state;
            if (state == BOARDING)
                start_station <= station_now;
        end
    end

    always @(*) begin
        done  = 0;
        error = 0;

        if (station_now >= start_station)
            stations_travelled = station_now - start_station;
        else
            stations_travelled = start_station - station_now;

        case(state)
            IDLE: begin
                if (board_btn)
                    next_state = BOARDING;
                else
                    next_state = IDLE;
            end

            BOARDING: begin
                if (low_balance_error)
                    next_state = ERROR_S;
                else
                    next_state = MOVING;
            end

            MOVING: begin
                if (exit_btn)
                    next_state = EXIT_S;
                else
                    next_state = MOVING;
            end

            RETURN_S: begin
                next_state = EXIT_S;
            end

            EXIT_S: begin
                done       = 1;
                next_state = IDLE;
            end

            ERROR_S: begin
                error      = 1;
                next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

endmodule
/////////////
module main_fsm(
    input  wire       clk,
    input  wire       reset,
    input  wire       manager_btn,
    input  wire       user_btn,
    input  wire [3:0] manager_id,
    input  wire [3:0] user_balance,
    input  wire       trip_done,
    output reg        manager_mode,
    output reg        user_mode,
    output reg        error
);

    // Replaced typedef enum (SystemVerilog) with localparam (Verilog)
    localparam [2:0]
        IDLE_S          = 3'd0,
        CHECK_MANAGER_S = 3'd1,
        MANAGER_MODE_S  = 3'd2,
        CHECK_USER_S    = 3'd3,
        USER_MODE_S     = 3'd4,
        ERROR_ST        = 3'd5;

    reg [2:0] state, next_state;

    always @(posedge clk or posedge reset) begin
        if (reset)
            state <= IDLE_S;
        else
            state <= next_state;
    end

    always @(*) begin
        manager_mode = 0;
        user_mode    = 0;
        error        = 0;

        case(state)
            IDLE_S: begin
                if (manager_btn)
                    next_state = CHECK_MANAGER_S;
                else if (user_btn)
                    next_state = CHECK_USER_S;
                else
                    next_state = IDLE_S;
            end

            CHECK_MANAGER_S: begin
                if (manager_id == 4'b1010)
                    next_state = MANAGER_MODE_S;
                else
                    next_state = ERROR_ST;
            end

            MANAGER_MODE_S: begin
                manager_mode = 1;
                if (manager_btn)
                    next_state = IDLE_S;
                else
                    next_state = MANAGER_MODE_S;
            end

            CHECK_USER_S: begin
                if (user_balance >= 6)
                    next_state = USER_MODE_S;
                else
                    next_state = ERROR_ST;
            end

            USER_MODE_S: begin
                user_mode = 1;
                if (trip_done)
                    next_state = IDLE_S;
                else
                    next_state = USER_MODE_S;
            end

            ERROR_ST: begin
                error      = 1;
                next_state = IDLE_S;
            end

            default: next_state = IDLE_S;
        endcase
    end

endmodule
/////////////
module buzzer(
    input  wire       clk,
    input  wire       reset,
    input  wire [1:0] mode,
    output reg        buzz
);

    reg [25:0] counter;
    reg        active;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            counter <= 26'd0;
            active  <= 1'b0;
            buzz    <= 1'b0;
        end else begin
            active <= (mode != 2'b00);

            if (active) begin
                if (counter < 26'd40_000_000)
                    counter <= counter + 1;
                else
                    counter <= 0;
            end else begin
                counter <= 0;
            end

            buzz <= 0;
            if (active) begin
                case(mode)
                    2'b01: buzz <= counter[10]; // beep type 1
                    2'b10: buzz <= counter[12]; // beep type 2
                    default: buzz <= 0;
                endcase
            end
        end
    end

endmodule
/////////////
module lcd_driver(
    input  wire       clk,
    input  wire       reset,
    input  wire [7:0] data_in,
    input  wire       send,
    output reg        rs,
    output reg        rw,
    output reg        e,
    output reg [7:0]  data
);

    reg [2:0] state;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= 0;
            e     <= 0;
            rs    <= 0;
            rw    <= 0;
            data  <= 0;
        end else begin
            case(state)
                0: begin
                    if (send) begin
                        data <= data_in;
                        rs   <= 1;
                        rw   <= 0;
                        state <= 1;
                    end
                end
                1: begin
                    e <= 1;
                    state <= 2;
                end
                2: begin
                    e <= 0;
                    state <= 0;
                end
            endcase
        end
    end

endmodule
/////////////
module lcd_display(
    input  wire       clk,
    input  wire       reset,
    input  wire [2:0] station,
    input  wire       manager_mode,
    input  wire       user_mode,
    input  wire [3:0] user_id,
    input  wire [3:0] balance,
    output wire       rs,
    output wire       rw,
    output wire       e,
    output wire [7:0] data
);

    reg [7:0] text [0:31];
    reg [5:0] index;
    reg       send;
    reg [7:0] char;
    reg       init_done;

    lcd_driver driver(
        .clk(clk),
        .reset(reset),
        .data_in(char),
        .send(send),
        .rs(rs),
        .rw(rw),
        .e(e),
        .data(data)
    );

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            index     <= 0;
            send      <= 0;
            init_done <= 0;
        end else begin
            if (!init_done) begin
                text[0]  <= "S"; text[1]  <= "t"; text[2]  <= "a"; text[3]  <= "t";
                text[4]  <= "i"; text[5]  <= "o"; text[6]  <= "n"; text[7]  <= ":";
                text[8]  <= station + 8'd48;
                text[9]  <= " ";
                text[10] <= "M"; text[11] <= "o";
                text[12] <= "d"; text[13] <= "e"; text[14] <= ":";
                text[15] <= manager_mode ? "M" : "U";

                text[16] <= "I"; text[17] <= "D"; text[18] <= ":";
                text[19] <= user_id + 8'd48;
                text[20] <= " "; text[21] <= "B"; text[22] <= "a"; text[23] <= "l";
                text[24] <= ":"; text[25] <= balance + 8'd48;
                text[26] <= " "; text[27] <= " ";
                text[28] <= " "; text[29] <= " ";
                text[30] <= " "; text[31] <= " ";

                init_done <= 1;
            end

            if (index < 32) begin
                char <= text[index];
                send <= 1;
                index <= index + 1;
            end else begin
                send      <= 0;
                index     <= 0;
                init_done <= 0;
            end
        end
    end

endmodule
////////////
module alu(
    input  wire [3:0] a,
    input  wire [3:0] b,
    input  wire [1:0] op,
    output reg  [3:0] result,
    output reg        cmp
);
    always @(*) begin
        result = 0;
        cmp    = 0;
        case(op)
            2'b00: result = a + b;
            2'b01: result = a - b;
            2'b10: cmp    = (a >= b);
        endcase
    end
endmodule
///////////
module metro_system(
    input  wire       clk,
    input  wire       reset,
    input  wire [3:0] manager_id,
    input  wire [2:0] user_id,
    input  wire       manager_btn,
    input  wire       user_btn,
    input  wire       charge_btn,
    input  wire       exit_btn,
    output wire [3:0] an,
    output wire [7:0] seg,
    output wire       led_manager,
    output wire       led_user,
    output wire [7:0] led,
    output wire       buzz,
    output wire       lcd_rs,
    output wire       lcd_rw,
    output wire       lcd_e,
    output wire [7:0] lcd_data
);

    wire mgr_clean, usr_clean, chg_clean, exit_clean;

    debouncer db_mgr (.clk(clk), .btn_in(manager_btn), .btn_out(mgr_clean));
    debouncer db_usr (.clk(clk), .btn_in(user_btn),    .btn_out(usr_clean));
    debouncer db_chg (.clk(clk), .btn_in(charge_btn),  .btn_out(chg_clean));
    debouncer db_exit(.clk(clk), .btn_in(exit_btn),    .btn_out(exit_clean));

    // ---- edge detect (convert debounced level to 1-cycle pulse) ----
    reg mgr_d, usr_d, chg_d, exit_d;
    wire mgr_pulse  = mgr_clean  & ~mgr_d;
    wire usr_pulse  = usr_clean  & ~usr_d;
    wire chg_pulse  = chg_clean  & ~chg_d;
    wire exit_pulse = exit_clean & ~exit_d;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            mgr_d  <= 1'b0;
            usr_d  <= 1'b0;
            chg_d  <= 1'b0;
            exit_d <= 1'b0;
        end else begin
            mgr_d  <= mgr_clean;
            usr_d  <= usr_clean;
            chg_d  <= chg_clean;
            exit_d <= exit_clean;
        end
    end

    // Track last request type to differentiate buzzer error types
    reg last_is_manager;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            last_is_manager <= 1'b0;
        end else begin
            if (mgr_pulse) last_is_manager <= 1'b1;
            else if (usr_pulse) last_is_manager <= 1'b0;
        end
    end

    wire [3:0] balance;
    reg        we_ram;
    reg [3:0]  ram_write_value;

    wire [2:0] stations_travelled;
    wire       done_trip;

    always @(*) begin
        we_ram          = 0;
        ram_write_value = balance;

        // manager charge: +1 each press (pulse)
        if (manager_mode && chg_pulse) begin
            if (balance < 4'd15) begin
                we_ram          = 1;
                ram_write_value = balance + 1;
            end
        end
        // trip finished: subtract cost = stations_travelled + 1
        else if (done_trip) begin
            if (balance >= (stations_travelled + 1)) begin
                we_ram          = 1;
                ram_write_value = balance - (stations_travelled + 1);
            end
        end
    end

    simple_ram ram(
        .clk(clk),
        .rst_all(reset),
        .we(we_ram),
        .addr(user_id),
        .data_in(ram_write_value),
        .data_out(balance)
    );

    wire manager_mode, user_mode, err_main;

    main_fsm fsm_main(
        .clk(clk),
        .reset(reset),
        .manager_btn(mgr_pulse),
        .user_btn(usr_pulse),
        .manager_id(manager_id),
        .user_balance(balance),
        .trip_done(done_trip),
        .manager_mode(manager_mode),
        .user_mode(user_mode),
        .error(err_main)
    );

    assign led_manager = manager_mode;
    assign led_user    = user_mode;

    wire err_metro;
    wire [2:0] station_core;

    metro_fsm fsm_metro(
        .clk(clk),
        .reset(reset),
        .board_btn(usr_pulse),
        .exit_btn(exit_pulse),
        .low_balance_error(balance < 6),
        .station_now(station_core),
        .done(done_trip),
        .error(err_metro),
        .stations_travelled(stations_travelled)
    );

    wire one_s, refresh;

    clock_manager clk_unit(
        .clk(clk),
        .rst(reset),
        .one_sec_pulse(one_s),
        .refresh_pulse(refresh)
    );

    wire [4:0] timer_val;

    metro_core_bidirectional core(
        .clk(clk),
        .rst(reset),
        .enable_count(user_mode ? one_s : 1'b0),
        .timer(timer_val),
        .station(station_core)
    );

    segment_mux seg_disp(
        .clk(clk),
        .rst(reset),
        .refresh_pulse(refresh),
        .timer_val(timer_val),
        .balance(balance),
        .seg_sel(an),
        .seg_data(seg)
    );

    // buzzer: different beep for manager-id error vs low-balance/user errors
    wire any_error = (err_main | err_metro);
    wire [1:0] buzz_mode =
        any_error ? (last_is_manager ? 2'b10 : 2'b01) : 2'b00;

    buzzer buzz_unit(
        .clk(clk),
        .reset(reset),
        .mode(buzz_mode),
        .buzz(buzz)
    );

    lcd_display lcd_unit(
        .clk(clk),
        .reset(reset),
        .station(station_core),
        .manager_mode(manager_mode),
        .user_mode(user_mode),
        .user_id({1'b0, user_id}),
        .balance(balance),
        .rs(lcd_rs),
        .rw(lcd_rw),
        .e(lcd_e),
        .data(lcd_data)
    );

    assign led[2:0] = station_core;
    assign led[3]   = user_mode;
    assign led[4]   = manager_mode;
    assign led[7:5] = manager_mode ? manager_id[2:0] : user_id;

endmodule
