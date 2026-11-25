// =============================================================================
// File: rvv_csr.v
// Module: rvv_csr
// Project: RISC-V Vector Extension (RVV 1.0) Co-Processor Core ASIC
// Description: Vector Control and Status Registers conforming to RVV 1.0:
//              - vtype: vill, vma, vta, vsew (8, 16, 32), vlmul (1, 2, 4, 8)
//              - vl: dynamic vector length clamped to VLMAX
//              - vlenb: read-only constant (VLEN / 8 = 32 bytes)
//              - vstart: starting vector element index
// =============================================================================

`timescale 1ns / 1ps

module rvv_csr #(
    parameter VLEN = 256
)(
    input  wire        clk,
    input  wire        rst_n,

    // Instruction Update Interface (vsetvli, vsetvl)
    input  wire        vset_en,
    input  wire [31:0] avl_in,        // Application Vector Length from rs1
    input  wire [2:0]  vsew_in,        // 000: 8-bit, 001: 16-bit, 010: 32-bit
    input  wire [2:0]  vlmul_in,       // 000: LMUL=1, 001: LMUL=2, 010: LMUL=4, 011: LMUL=8
    input  wire        vta_in,
    input  wire        vma_in,

    // Outputs to Vector Execution Pipeline
    output reg  [31:0] vtype,
    output reg  [7:0]  vl,             // Active Vector Length (0..32)
    output wire [7:0]  vlenb,          // VLEN in bytes = 32
    output reg  [7:0]  vstart,
    output wire [2:0]  cur_sew,        // 0: 8-bit, 1: 16-bit, 2: 32-bit
    output wire [2:0]  cur_lmul,
    output wire        vill
);

    assign vlenb = (VLEN >> 3); // 32 bytes
    assign vill  = vtype[31];
    assign cur_sew  = vtype[5:3];
    assign cur_lmul = vtype[2:0];

    // Compute VLMAX = (VLEN / SEW) * LMUL
    function [7:0] calc_vlmax(input [2:0] sew, input [2:0] lmul);
        reg [7:0] base_elem;
        begin
            case (sew)
                3'b000: base_elem = 8'd32; // 256 / 8 = 32 elements
                3'b001: base_elem = 8'd16; // 256 / 16 = 16 elements
                3'b010: base_elem = 8'd8;  // 256 / 32 = 8 elements
                default: base_elem = 8'd8;
            endcase

            case (lmul)
                3'b000: calc_vlmax = base_elem;
                3'b001: calc_vlmax = base_elem << 1;
                3'b010: calc_vlmax = base_elem << 2;
                default: calc_vlmax = base_elem;
            endcase
        end
    endfunction

    wire [7:0] vlmax = calc_vlmax(vsew_in, vlmul_in);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vtype  <= 32'h00000000; // SEW=8, LMUL=1 default
            vl     <= 8'd32;
            vstart <= 8'd0;
        end else begin
            if (vset_en) begin
                if (vsew_in > 3'b010) begin // SEW > 32 not supported in this profile
                    vtype <= {1'b1, 31'd0}; // vill = 1
                    vl    <= 8'd0;
                end else begin
                    vtype <= {1'b0, 23'd0, vma_in, vta_in, vsew_in, vlmul_in};
                    if (avl_in <= vlmax)
                        vl <= avl_in[7:0];
                    else
                        vl <= vlmax;
                end
                vstart <= 8'd0;
            end
        end
    end

endmodule
