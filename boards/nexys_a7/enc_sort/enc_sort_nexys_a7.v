module enc_sort_nexys_a7 (
    input  wire clock,
    input  wire cpu_resetn,
    input  wire uart_rx,
    input  wire sw_mode,
    output wire uart_tx,
    output wire led_mode
);
  // Divide the 100 MHz board clock down to 25 MHz, which leaves timing slack for the SE unit.
  reg [1:0] clock_div;
  initial clock_div = 2'd0;
  always @(posedge clock) clock_div <= clock_div + 2'd1;
  wire clock_25mhz = clock_div[1];

  // CPU_RESETN is active-low, RVX expects an active-high reset.
  reg reset;
  always @(posedge clock_25mhz) reset <= !cpu_resetn;

      // Synchronize the physical mode switch
    (* ASYNC_REG = "TRUE" *) reg sw_meta;
    (* ASYNC_REG = "TRUE" *) reg sw_sync;

    always @(posedge clock_25mhz) begin
        sw_meta <= sw_mode;
        sw_sync <= sw_meta;
    end

    // Indicate selected mode on LED0
    assign led_mode = sw_sync;

  rvx_se #(
    .CLOCK_FREQUENCY  (25000000         ),
    .UART_BAUD_RATE   (115200           ),
    .MEMORY_INIT_FILE ("enc_sort.hex"   )
  ) rvx_instance (
    .clock            (clock_25mhz      ),
    .reset            (reset            ),
    .halt             (1'b0             ),
    .uart_rx          (uart_rx          ),
    .uart_tx          (uart_tx          ),
    .gpio_input     (sw_sync       ),
    .gpio_oe          (                 ),
    .gpio_output      (                 ),
    .sclk             (                 ),
    .pico             (                 ),
    .poci             (1'b0             ),
    .cs               (                 )
  );

endmodule
