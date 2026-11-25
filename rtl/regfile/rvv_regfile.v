// =============================================================================
// File: rvv_regfile.v
// Module: rvv_regfile
// Project: RISC-V Vector Extension (RVV 1.0) Co-Processor Core ASIC
// Description: Multi-Ported Vector Register File.
//              Contains 32 vector registers (V0 to V31), each VLEN = 256 bits.
//              Provides two 256-bit read ports (vs1, vs2), dedicated V0 mask port,
//              and one 256-bit write port (vd).
// =============================================================================

`timescale 1ns / 1ps

module rvv_regfile #(
    parameter VLEN = 256
)(
    input  wire            clk,
    input  wire            rst_n,

    // Read Port 1 (vs1)
    input  wire [4:0]      vs1_addr,
    output wire [VLEN-1:0] vs1_data,

    // Read Port 2 (vs2)
    input  wire [4:0]      vs2_addr,
    output wire [VLEN-1:0] vs2_data,

    // Dedicated Mask Port (v0) & Destination Old-Value / Store Read Port (vd/vs3)
    input  wire [4:0]      vd_rd_addr,
    output wire [VLEN-1:0] vd_old_data,
    output wire [VLEN-1:0] v0_mask,

    // Write Port (vd)
    input  wire            vd_we,
    input  wire [4:0]      vd_addr,
    input  wire [VLEN-1:0] vd_data
);

    reg [VLEN-1:0] vreg [0:31];
    integer i;

    // Asynchronous / Combinational Reads
    assign vs1_data    = vreg[vs1_addr];
    assign vs2_data    = vreg[vs2_addr];
    assign vd_old_data = vreg[vd_rd_addr];
    assign v0_mask     = vreg[0];

    // Synchronous Writes
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                vreg[i] <= {VLEN{1'b0}};
            end
        end else begin
            if (vd_we) begin
                vreg[vd_addr] <= vd_data;
            end
        end
    end

endmodule
