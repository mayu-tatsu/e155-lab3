// clk_gen.sv
// Mayu Tatsumi; mtatsumi@g.hmc.edu
// 2025-09-22

// Generates a 6 MHz clock using the iCE40UP's onboard
// high-speed oscillator, then divides it to 100Hz.
// The module, HSCOSC, takes in a CLKHF_DIV to specify
// frequency and outputs the new clk from the port CLKHF.

module clk_gen(
	output logic clk
);

		
	// 6 MHz clk generation
	logic clk_6mhz;
	HSOSC #(.CLKHF_DIV(2'b11))
		hf_osc (.CLKHFPU(1'b1), .CLKHFEN(1'b1), .CLKHF(clk_6mhz));

	// 100 Hz clock divider
	// 6,000,000 / 100 = 60,000 / 2 = 30,000 counter

	logic [31:0] counter;
	logic        clk_divided;

	always_ff @(posedge clk_6mhz) begin
		if (counter < 32'd30000) begin
			counter <= counter + 1;
		end else begin
			counter <= 32'b0;
			clk_divided <= ~clk_divided;
		end
	end

	assign clk = clk_divided;
endmodule