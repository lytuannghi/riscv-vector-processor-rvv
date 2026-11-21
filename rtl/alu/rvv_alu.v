// =============================================================================
// File: rvv_alu.v
// Module: rvv_alu
// Project: RISC-V Vector Extension (RVV 1.0) Co-Processor Core ASIC
// Description: Multi-Width SIMD Vector Arithmetic Logic Unit (VLEN = 256 bits).
//              Supports SEW = 8-bit (32 lanes), 16-bit (16 lanes), 32-bit (8 lanes).
//              Executes ADD, SUB, MUL, AND, OR, XOR, and REDSUM with active
//              element masking via V0 and tail handling.
// =============================================================================

`timescale 1ns / 1ps

module rvv_alu #(
    parameter VLEN = 256
)(
    input  wire [VLEN-1:0] vs1_data,
    input  wire [VLEN-1:0] vs2_data,
    input  wire [VLEN-1:0] vd_old,
    input  wire [VLEN-1:0] v0_mask,

    input  wire [3:0]      alu_op,     // 0:ADD, 1:SUB, 2:MUL, 3:AND, 4:OR, 5:XOR, 6:REDSUM
    input  wire [2:0]      sew,        // 0: 8-bit, 1: 16-bit, 2: 32-bit
    input  wire [7:0]      vl,
    input  wire            vm,         // 1: unmasked, 0: masked by v0

    output reg  [VLEN-1:0] vd_result
);

    integer i;

    // 8-bit Lane calculation
    reg [7:0]  res8 [0:31];
    reg [15:0] res16 [0:15];
    reg [31:0] res32 [0:7];

    reg [31:0] redsum_accum;

    always @(*) begin
        vd_result = vd_old;

        case (sew)
            3'b000: begin // SEW = 8-bit (32 elements)
                if (alu_op == 4'd6) begin // REDSUM
                    redsum_accum = vs1_data[7:0];
                    for (i = 0; i < 32; i = i + 1) begin
                        if (i < vl && (vm || v0_mask[i])) begin
                            redsum_accum = redsum_accum + vs2_data[i*8 +: 8];
                        end
                    end
                    vd_result = {vd_old[VLEN-1:8], redsum_accum[7:0]};
                end else begin
                    for (i = 0; i < 32; i = i + 1) begin
                        if (i < vl && (vm || v0_mask[i])) begin
                            case (alu_op)
                                4'd0: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8] + vs1_data[i*8 +: 8];
                                4'd1: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8] - vs1_data[i*8 +: 8];
                                4'd2: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8] * vs1_data[i*8 +: 8];
                                4'd3: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8] & vs1_data[i*8 +: 8];
                                4'd4: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8] | vs1_data[i*8 +: 8];
                                4'd5: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8] ^ vs1_data[i*8 +: 8];
                                default: vd_result[i*8 +: 8] = vs2_data[i*8 +: 8];
                            endcase
                        end
                    end
                end
            end

            3'b001: begin // SEW = 16-bit (16 elements)
                if (alu_op == 4'd6) begin // REDSUM
                    redsum_accum = vs1_data[15:0];
                    for (i = 0; i < 16; i = i + 1) begin
                        if (i < vl && (vm || v0_mask[i])) begin
                            redsum_accum = redsum_accum + vs2_data[i*16 +: 16];
                        end
                    end
                    vd_result = {vd_old[VLEN-1:16], redsum_accum[15:0]};
                end else begin
                    for (i = 0; i < 16; i = i + 1) begin
                        if (i < vl && (vm || v0_mask[i])) begin
                            case (alu_op)
                                4'd0: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16] + vs1_data[i*16 +: 16];
                                4'd1: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16] - vs1_data[i*16 +: 16];
                                4'd2: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16] * vs1_data[i*16 +: 16];
                                4'd3: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16] & vs1_data[i*16 +: 16];
                                4'd4: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16] | vs1_data[i*16 +: 16];
                                4'd5: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16] ^ vs1_data[i*16 +: 16];
                                default: vd_result[i*16 +: 16] = vs2_data[i*16 +: 16];
                            endcase
                        end
                    end
                end
            end

            default: begin // SEW = 32-bit (8 elements)
                if (alu_op == 4'd6) begin // REDSUM
                    redsum_accum = vs1_data[31:0];
                    for (i = 0; i < 8; i = i + 1) begin
                        if (i < vl && (vm || v0_mask[i])) begin
                            redsum_accum = redsum_accum + vs2_data[i*32 +: 32];
                        end
                    end
                    vd_result = {vd_old[VLEN-1:32], redsum_accum};
                end else begin
                    for (i = 0; i < 8; i = i + 1) begin
                        if (i < vl && (vm || v0_mask[i])) begin
                            case (alu_op)
                                4'd0: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32] + vs1_data[i*32 +: 32];
                                4'd1: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32] - vs1_data[i*32 +: 32];
                                4'd2: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32] * vs1_data[i*32 +: 32];
                                4'd3: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32] & vs1_data[i*32 +: 32];
                                4'd4: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32] | vs1_data[i*32 +: 32];
                                4'd5: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32] ^ vs1_data[i*32 +: 32];
                                default: vd_result[i*32 +: 32] = vs2_data[i*32 +: 32];
                            endcase
                        end
                    end
                end
            end
        endcase
    end

endmodule
