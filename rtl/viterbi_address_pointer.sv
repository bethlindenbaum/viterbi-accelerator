`timescale 1ns/1ps
`default_nettype none
// Byte addresses for 32-bit survivor words. ADDR_WIDTH >= 3.
// No memory write is performed here; done in the parent qualifies address_out.
module viterbi_address_pointer #(parameter integer ADDR_WIDTH=32)(
    input wire clk, rst, initialize, commit,
    input wire [ADDR_WIDTH-1:0] survivor_base_addr,
    output reg [ADDR_WIDTH-1:0] address_out
);
    reg [ADDR_WIDTH-1:0] next_address;
    always @(posedge clk) begin
        if (rst) begin
            next_address <= 0;
            address_out <= 0;
        end else if (initialize) begin
            next_address <= survivor_base_addr;
            address_out <= survivor_base_addr;
        end else if (commit) begin
            // Publish the address of THIS result, then advance the private pointer.
            address_out <= next_address;
            next_address <= next_address + {{(ADDR_WIDTH-3){1'b0}}, 3'd4};
        end
    end
endmodule
`default_nettype wire
