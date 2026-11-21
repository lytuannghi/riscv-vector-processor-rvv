// =============================================================================
// File: rvv_decoder.v
// Module: rvv_decoder
// Project: RISC-V Vector Extension (RVV 1.0) Co-Processor Core ASIC
// Description: Vector Instruction Decoder conforming to RVV 1.0 specification.
//              Decodes: vsetvli, vadd, vsub, vmul, vand, vor, vxor, vredsum,
//              and vector load/store memory operations (vle8/16/32, vse8/16/32).
// =============================================================================

`timescale 1ns / 1ps

module rvv_decoder (
    input  wire [31:0] inst,

    // Decoded Control Signals
    output reg         is_vset,
    output reg         is_valup,
    output reg         is_vload,
    output reg         is_vstore,
    output reg         is_vred,

    // Operand Selectors
    output wire [4:0]  vd,
    output wire [4:0]  vs1,
    output wire [4:0]  vs2,
    output wire        vm,            // Vector mask bit (0: masked by v0, 1: unmasked)
    output reg  [3:0]  alu_op,        // 0: ADD, 1: SUB, 2: MUL, 3: AND, 4: OR, 5: XOR, 6: REDSUM
    output wire        is_vx,         // 1 if scalar operand from rs1

    // Configuration Fields for vsetvli
    output wire [2:0]  vsew_field,
    output wire [2:0]  vlmul_field,
    output wire        vta_field,
    output wire        vma_field
);

    wire [6:0] opcode = inst[6:0];
    wire [2:0] funct3 = inst[14:12];
    wire [5:0] funct6 = inst[31:26];

    assign vd  = inst[11:7];
    assign vs1 = inst[19:15];
    assign vs2 = inst[24:20];
    assign vm  = inst[25];

    assign vsew_field  = inst[25:23];
    assign vlmul_field = inst[22:20];
    assign vta_field   = inst[26];
    assign vma_field   = inst[27];

    assign is_vx = (funct3 == 3'b100 || funct3 == 3'b110);

    always @(*) begin
        is_vset   = 1'b0;
        is_valup  = 1'b0;
        is_vload  = 1'b0;
        is_vstore = 1'b0;
        is_vred   = 1'b0;
        alu_op    = 4'd0;

        case (opcode)
            7'b1010111: begin // OP-V
                if (funct3 == 3'b111) begin
                    is_vset = 1'b1;
                end else begin
                    is_valup = 1'b1;
                    case (funct6)
                        6'b000000: alu_op = 4'd0; // vadd
                        6'b000010: alu_op = 4'd1; // vsub
                        6'b100101: alu_op = 4'd2; // vmul
                        6'b001001: alu_op = 4'd3; // vand
                        6'b001010: alu_op = 4'd4; // vor
                        6'b001011: alu_op = 4'd5; // vxor
                        6'b000001: begin          // vredsum
                            alu_op  = 4'd6;
                            is_vred = 1'b1;
                        end
                        default: alu_op = 4'd0;
                    endcase
                end
            end

            7'b0000111: begin // LOAD-FP / LOAD-V
                is_vload = 1'b1;
            end

            7'b0100111: begin // STORE-FP / STORE-V
                is_vstore = 1'b1;
            end

            default: ;
        endcase
    end

endmodule
