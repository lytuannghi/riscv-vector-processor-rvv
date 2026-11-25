// =============================================================================
// File: rvv_coprocessor_top.v
// Module: rvv_coprocessor_top
// Project: RISC-V Vector Extension (RVV 1.0) Co-Processor Core ASIC
// Description: Full-Flow Synthesizable Top-Level ASIC Vector Co-Processor.
//              - Conforms to RISC-V Vector Extension v1.0
//              - Parameterized VLEN = 256 bits, configurable SEW (8, 16, 32)
//              - Multi-lane SIMD Arithmetic, Bitwise, Reduction, and Masking
//              - AXI4 Master Vector Load/Store Unit (LSU)
// =============================================================================

`timescale 1ns / 1ps

module rvv_coprocessor_top #(
    parameter VLEN = 256
)(
    input  wire            clk,
    input  wire            rst_n,

    // Scalar CPU Co-Processor Instruction Interface
    input  wire            inst_valid,
    input  wire [31:0]      inst,
    input  wire [31:0]      rs1_val,       // AVL or Scalar operand or Memory Base Address
    output wire [31:0]      rd_val,        // Returned scalar result (e.g. vl from vsetvli)
    output wire            core_busy,
    output wire            core_done,

    // AXI4 Master Interface (Memory Bus)
    output wire [31:0]      m_axi_awaddr,
    output wire [7:0]       m_axi_awlen,
    output wire [2:0]       m_axi_awsize,
    output wire [1:0]       m_axi_awburst,
    output wire            m_axi_awvalid,
    input  wire            m_axi_awready,

    output wire [31:0]      m_axi_wdata,
    output wire [3:0]       m_axi_wstrb,
    output wire            m_axi_wlast,
    output wire            m_axi_wvalid,
    input  wire            m_axi_wready,

    input  wire [1:0]       m_axi_bresp,
    input  wire            m_axi_bvalid,
    output wire            m_axi_bready,

    output wire [31:0]      m_axi_araddr,
    output wire [7:0]       m_axi_arlen,
    output wire [2:0]       m_axi_arsize,
    output wire [1:0]       m_axi_arburst,
    output wire            m_axi_arvalid,
    input  wire            m_axi_arready,

    input  wire [31:0]      m_axi_rdata,
    input  wire [1:0]       m_axi_rresp,
    input  wire            m_axi_rlast,
    input  wire            m_axi_rvalid,
    output wire            m_axi_rready
);

    // Decoder Signals
    wire        is_vset;
    wire        is_valup;
    wire        is_vload;
    wire        is_vstore;
    wire        is_vred;
    wire [4:0]  vd;
    wire [4:0]  vs1;
    wire [4:0]  vs2;
    wire        vm;
    wire [3:0]  alu_op;
    wire        is_vx;
    wire [2:0]  vsew_field;
    wire [2:0]  vlmul_field;
    wire        vta_field;
    wire        vma_field;

    rvv_decoder u_dec (
        .inst        (inst),
        .is_vset     (is_vset),
        .is_valup    (is_valup),
        .is_vload    (is_vload),
        .is_vstore   (is_vstore),
        .is_vred     (is_vred),
        .vd          (vd),
        .vs1         (vs1),
        .vs2         (vs2),
        .vm          (vm),
        .alu_op      (alu_op),
        .is_vx       (is_vx),
        .vsew_field  (vsew_field),
        .vlmul_field (vlmul_field),
        .vta_field   (vta_field),
        .vma_field   (vma_field)
    );

    // CSR Signals
    wire [31:0] vtype;
    wire [7:0]  vl;
    wire [7:0]  vlenb;
    wire [7:0]  vstart;
    wire [2:0]  cur_sew;
    wire [2:0]  cur_lmul;
    wire        vill;

    assign rd_val = {24'd0, vl};

    rvv_csr #(
        .VLEN (VLEN)
    ) u_csr (
        .clk       (clk),
        .rst_n     (rst_n),
        .vset_en   (inst_valid && is_vset),
        .avl_in    (rs1_val),
        .vsew_in   (vsew_field),
        .vlmul_in  (vlmul_field),
        .vta_in    (vta_field),
        .vma_in    (vma_field),
        .vtype     (vtype),
        .vl        (vl),
        .vlenb     (vlenb),
        .vstart    (vstart),
        .cur_sew   (cur_sew),
        .cur_lmul  (cur_lmul),
        .vill      (vill)
    );

    // Register File Signals
    wire [VLEN-1:0] vs1_reg_data;
    wire [VLEN-1:0] vs2_reg_data;
    wire [VLEN-1:0] v0_mask;
    wire [VLEN-1:0] vd_old_data;
    reg             vd_we;
    reg  [4:0]      vd_addr;
    reg  [VLEN-1:0] vd_write_data;

    rvv_regfile #(
        .VLEN (VLEN)
    ) u_rf (
        .clk        (clk),
        .rst_n      (rst_n),
        .vs1_addr   (vs1),
        .vs1_data   (vs1_reg_data),
        .vs2_addr   (vs2),
        .vs2_data   (vs2_reg_data),
        .vd_rd_addr (vd),
        .vd_old_data(vd_old_data),
        .v0_mask    (v0_mask),
        .vd_we      (vd_we),
        .vd_addr    (vd_addr),
        .vd_data    (vd_write_data)
    );

    // Scalar broadcast for .vx instructions
    wire [VLEN-1:0] vs1_eff_data;
    generate
        genvar g;
        for (g = 0; g < VLEN/32; g = g + 1) begin : gen_scalar_broadcast
            assign vs1_eff_data[g*32 +: 32] = is_vx ? rs1_val : vs1_reg_data[g*32 +: 32];
        end
    endgenerate

    // Vector ALU
    wire [VLEN-1:0] alu_result;
    rvv_alu #(
        .VLEN (VLEN)
    ) u_alu (
        .vs1_data  (vs1_eff_data),
        .vs2_data  (vs2_reg_data),
        .vd_old    (vd_old_data),
        .v0_mask   (v0_mask),
        .alu_op    (alu_op),
        .sew       (cur_sew),
        .vl        (vl),
        .vm        (vm),
        .vd_result (alu_result)
    );

    // Vector LSU
    wire            lsu_done;
    wire            lsu_busy;
    wire [VLEN-1:0] lsu_load_data;

    rvv_lsu #(
        .VLEN (VLEN)
    ) u_lsu (
        .clk          (clk),
        .rst_n        (rst_n),
        .lsu_start    (inst_valid && (is_vload || is_vstore)),
        .lsu_is_store (is_vstore),
        .base_addr    (rs1_val),
        .vl           (vl),
        .sew          (cur_sew),
        .store_data   (vd_old_data),
        .load_data    (lsu_load_data),
        .lsu_done     (lsu_done),
        .lsu_busy     (lsu_busy),
        .m_axi_awaddr (m_axi_awaddr),
        .m_axi_awlen  (m_axi_awlen),
        .m_axi_awsize (m_axi_awsize),
        .m_axi_awburst(m_axi_awburst),
        .m_axi_awvalid(m_axi_awvalid),
        .m_axi_awready(m_axi_awready),
        .m_axi_wdata  (m_axi_wdata),
        .m_axi_wstrb  (m_axi_wstrb),
        .m_axi_wlast  (m_axi_wlast),
        .m_axi_wvalid (m_axi_wvalid),
        .m_axi_wready (m_axi_wready),
        .m_axi_bresp  (m_axi_bresp),
        .m_axi_bvalid (m_axi_bvalid),
        .m_axi_bready (m_axi_bready),
        .m_axi_araddr (m_axi_araddr),
        .m_axi_arlen  (m_axi_arlen),
        .m_axi_arsize (m_axi_arsize),
        .m_axi_arburst(m_axi_arburst),
        .m_axi_arvalid(m_axi_arvalid),
        .m_axi_arready(m_axi_arready),
        .m_axi_rdata  (m_axi_rdata),
        .m_axi_rresp  (m_axi_rresp),
        .m_axi_rlast  (m_axi_rlast),
        .m_axi_rvalid (m_axi_rvalid),
        .m_axi_rready (m_axi_rready)
    );

    // Co-Processor Control FSM
    reg alu_done_pulse;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            vd_we          <= 1'b0;
            vd_addr        <= 5'd0;
            vd_write_data  <= {VLEN{1'b0}};
            alu_done_pulse <= 1'b0;
        end else begin
            vd_we          <= 1'b0;
            alu_done_pulse <= 1'b0;

            if (inst_valid && is_valup) begin
                // ALU operation executes in 1 cycle
                vd_we          <= 1'b1;
                vd_addr        <= vd;
                vd_write_data  <= alu_result;
                alu_done_pulse <= 1'b1;
            end else if (lsu_done && is_vload) begin
                vd_we          <= 1'b1;
                vd_addr        <= vd;
                vd_write_data  <= lsu_load_data;
            end
        end
    end

    assign core_busy = lsu_busy;
    assign core_done = is_vset ? inst_valid : (alu_done_pulse | lsu_done);

endmodule
