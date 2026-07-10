// traffic_light_fsm.v
// Two-way intersection traffic light controller.
// Cycles: NS Green -> NS Yellow -> All Red -> EW Green -> EW Yellow
//         -> All Red -> repeat
// Timing is expressed in clock cycles (parameterized) so simulation
// runs fast; on real hardware you'd derive a slow "tick" clock from
// a divider so GREEN_TIME cycles = real seconds.

module traffic_light_fsm #(
    parameter GREEN_TIME   = 8,   // cycles the green light stays on
    parameter YELLOW_TIME  = 3,   // cycles the yellow light stays on
    parameter ALL_RED_TIME = 2,   // safety clearance before changing direction
    parameter PED_TIME     = 4    // cycles pedestrian walk stays active
) (
    input  wire       clk,
    input  wire       rst_n,          // active-low synchronous reset
    input  wire       enable,         // 0 holds the current state
    input  wire       ped_request,    // latched and served after the current phase
    input  wire       emergency_mode, // forces both directions red
    output reg  [1:0] ns_light,       // 2'b00=RED 2'b01=YELLOW 2'b10=GREEN
    output reg  [1:0] ew_light,
    output reg        ped_walk        // 1 while pedestrians may cross
);

    localparam RED    = 2'b00;
    localparam YELLOW = 2'b01;
    localparam GREEN  = 2'b10;

    localparam S_NS_GREEN  = 3'd0;
    localparam S_NS_YELLOW = 3'd1;
    localparam S_EW_GREEN  = 3'd2;
    localparam S_EW_YELLOW = 3'd3;
    localparam S_ALL_RED   = 3'd4;
    localparam S_PED_CROSS = 3'd5;
    localparam S_EMERGENCY = 3'd6;

    localparam DIR_NS = 1'b0;
    localparam DIR_EW = 1'b1;

    reg [2:0]  state, next_state;
    reg [31:0] counter;
    reg        next_green_dir;
    reg        pending_ped;

    // ---- next-state logic (combinational) ----
    always @(*) begin
        case (state)
            S_NS_GREEN:  next_state = (counter == GREEN_TIME  - 1) ? S_NS_YELLOW : S_NS_GREEN;
            S_NS_YELLOW: next_state = (counter == YELLOW_TIME - 1) ? S_ALL_RED   : S_NS_YELLOW;
            S_EW_GREEN:  next_state = (counter == GREEN_TIME  - 1) ? S_EW_YELLOW : S_EW_GREEN;
            S_EW_YELLOW: next_state = (counter == YELLOW_TIME - 1) ? S_ALL_RED   : S_EW_YELLOW;
            S_ALL_RED: begin
                if (counter == ALL_RED_TIME - 1)
                    next_state = pending_ped ? S_PED_CROSS :
                                 (next_green_dir == DIR_NS ? S_NS_GREEN : S_EW_GREEN);
                else
                    next_state = S_ALL_RED;
            end
            S_PED_CROSS: begin
                if (counter == PED_TIME - 1)
                    next_state = (next_green_dir == DIR_NS) ? S_NS_GREEN : S_EW_GREEN;
                else
                    next_state = S_PED_CROSS;
            end
            S_EMERGENCY: next_state = S_NS_GREEN;
            default:     next_state = S_NS_GREEN;
        endcase
    end

    // ---- state register + timing counter (sequential) ----
    always @(posedge clk) begin
        if (!rst_n) begin
            state          <= S_NS_GREEN;
            counter        <= 32'd0;
            next_green_dir <= DIR_EW;
            pending_ped    <= 1'b0;
        end else if (emergency_mode) begin
            state          <= S_EMERGENCY;
            counter        <= 32'd0;
            next_green_dir <= DIR_NS;
            pending_ped    <= 1'b0;
        end else if (!enable) begin
            state       <= state;
            counter     <= counter;
            pending_ped <= pending_ped | ped_request;
        end else begin
            state <= next_state;

            if (next_state != state)
                counter <= 32'd0;
            else
                counter <= counter + 32'd1;

            if (ped_request)
                pending_ped <= 1'b1;
            else if (state == S_PED_CROSS && next_state != state)
                pending_ped <= 1'b0;

            if (state == S_NS_YELLOW && next_state == S_ALL_RED)
                next_green_dir <= DIR_EW;
            else if (state == S_EW_YELLOW && next_state == S_ALL_RED)
                next_green_dir <= DIR_NS;
        end
    end

    // ---- output logic (Moore machine: outputs depend only on state) ----
    always @(*) begin
        case (state)
            S_NS_GREEN:  begin ns_light = GREEN;  ew_light = RED;    ped_walk = 1'b0; end
            S_NS_YELLOW: begin ns_light = YELLOW; ew_light = RED;    ped_walk = 1'b0; end
            S_EW_GREEN:  begin ns_light = RED;    ew_light = GREEN;  ped_walk = 1'b0; end
            S_EW_YELLOW: begin ns_light = RED;    ew_light = YELLOW; ped_walk = 1'b0; end
            S_PED_CROSS: begin ns_light = RED;    ew_light = RED;    ped_walk = 1'b1; end
            default:     begin ns_light = RED;    ew_light = RED;    ped_walk = 1'b0; end
        endcase
    end

endmodule
