// =============================================================================
// File: rvv_lsu.v
// Module: rvv_lsu
// Project: RISC-V Vector Extension (RVV 1.0) Co-Processor Core ASIC
// Description: Vector Load/Store Unit (LSU) translating vector memory requests
//              (vle8/16/32, vse8/16/32) into AXI4 Master burst transactions.
// =============================================================================

`timescale 1ns / 1ps

module rvv_lsu #(
    parameter VLEN = 256
)(
    input  wire            clk,
    input  wire            rst_n,

    // Command Interface from RVV Core Pipeline
    input  wire            lsu_start,
    input  wire            lsu_is_store,  // 0: Load (vle), 1: Store (vse)
    input  wire [31:0]      base_addr,
    input  wire [7:0]       vl,
    input  wire [2:0]       sew,           // 0: 8-bit, 1: 16-bit, 2: 32-bit
    input  wire [VLEN-1:0]  store_data,
    output reg  [VLEN-1:0]  load_data,
    output reg             lsu_done,
    output reg             lsu_busy,

    // AXI4 Master Interface
    // Write Address
    output reg  [31:0]      m_axi_awaddr,
    output reg  [7:0]       m_axi_awlen,
    output reg  [2:0]       m_axi_awsize,
    output reg  [1:0]       m_axi_awburst,
    output reg              m_axi_awvalid,
    input  wire             m_axi_awready,

    // Write Data
    output reg  [31:0]      m_axi_wdata,
    output reg  [3:0]       m_axi_wstrb,
    output reg              m_axi_wlast,
    output reg              m_axi_wvalid,
    input  wire             m_axi_wready,

    // Write Response
    input  wire [1:0]       m_axi_bresp,
    input  wire             m_axi_bvalid,
    output reg              m_axi_bready,

    // Read Address
    output reg  [31:0]      m_axi_araddr,
    output reg  [7:0]       m_axi_arlen,
    output reg  [2:0]       m_axi_arsize,
    output reg  [1:0]       m_axi_arburst,
    output reg              m_axi_arvalid,
    input  wire             m_axi_arready,

    // Read Data
    input  wire [31:0]      m_axi_rdata,
    input  wire [1:0]       m_axi_rresp,
    input  wire             m_axi_rlast,
    input  wire             m_axi_rvalid,
    output reg              m_axi_rready
);

    localparam LSU_IDLE     = 3'd0;
    localparam LSU_AR_START = 3'd1;
    localparam LSU_R_BURST  = 3'd2;
    localparam LSU_AW_START = 3'd3;
    localparam LSU_W_BURST  = 3'd4;
    localparam LSU_B_WAIT   = 3'd5;
    localparam LSU_FINISH   = 3'd6;

    reg [2:0] state;
    reg [2:0] beat_count;
    reg [2:0] total_beats;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= LSU_IDLE;
            lsu_done      <= 1'b0;
            lsu_busy      <= 1'b0;
            load_data     <= {VLEN{1'b0}};
            beat_count    <= 3'd0;
            total_beats   <= 3'd7; // 8 beats = 256 bits

            m_axi_awaddr  <= 32'd0;
            m_axi_awlen   <= 8'd7; // 8 beats
            m_axi_awsize  <= 3'b010; // 4 bytes
            m_axi_awburst <= 2'b01;  // INCR
            m_axi_awvalid <= 1'b0;

            m_axi_wdata   <= 32'd0;
            m_axi_wstrb   <= 4'b1111;
            m_axi_wlast   <= 1'b0;
            m_axi_wvalid  <= 1'b0;
            m_axi_bready  <= 1'b0;

            m_axi_araddr  <= 32'd0;
            m_axi_arlen   <= 8'd7;
            m_axi_arsize  <= 3'b010;
            m_axi_arburst <= 2'b01;
            m_axi_arvalid <= 1'b0;
            m_axi_rready  <= 1'b0;
        end else begin
            lsu_done <= 1'b0;

            case (state)
                LSU_IDLE: begin
                    lsu_busy <= 1'b0;
                    if (lsu_start) begin
                        lsu_busy   <= 1'b1;
                        beat_count <= 3'd0;

                        if (lsu_is_store) begin
                            m_axi_awaddr  <= base_addr;
                            m_axi_awlen   <= 8'd7;
                            m_axi_awvalid <= 1'b1;
                            state         <= LSU_AW_START;
                        end else begin
                            m_axi_araddr  <= base_addr;
                            m_axi_arlen   <= 8'd7;
                            m_axi_arvalid <= 1'b1;
                            state         <= LSU_AR_START;
                        end
                    end
                end

                LSU_AR_START: begin
                    if (m_axi_arvalid && m_axi_arready) begin
                        m_axi_arvalid <= 1'b0;
                        m_axi_rready  <= 1'b1;
                        state         <= LSU_R_BURST;
                    end
                end

                LSU_R_BURST: begin
                    if (m_axi_rvalid && m_axi_rready) begin
                        load_data[beat_count*32 +: 32] <= m_axi_rdata;
                        beat_count <= beat_count + 3'd1;
                        if (beat_count == 3'd7 || m_axi_rlast) begin
                            m_axi_rready <= 1'b0;
                            state        <= LSU_FINISH;
                        end
                    end
                end

                LSU_AW_START: begin
                    if (m_axi_awvalid && m_axi_awready) begin
                        m_axi_awvalid <= 1'b0;
                        m_axi_wdata   <= store_data[31:0];
                        m_axi_wvalid  <= 1'b1;
                        m_axi_wlast   <= 1'b0;
                        beat_count    <= 3'd0;
                        state         <= LSU_W_BURST;
                    end
                end

                LSU_W_BURST: begin
                    if (m_axi_wvalid && m_axi_wready) begin
                        if (beat_count == 3'd7) begin
                            m_axi_wvalid <= 1'b0;
                            m_axi_wlast  <= 1'b0;
                            m_axi_bready <= 1'b1;
                            state        <= LSU_B_WAIT;
                        end else begin
                            beat_count   <= beat_count + 3'd1;
                            m_axi_wdata  <= store_data[(beat_count+1)*32 +: 32];
                            m_axi_wvalid <= 1'b1;
                            if (beat_count + 3'd1 == 3'd7) begin
                                m_axi_wlast <= 1'b1;
                            end
                        end
                    end
                end

                LSU_B_WAIT: begin
                    if (m_axi_bvalid && m_axi_bready) begin
                        m_axi_bready <= 1'b0;
                        state        <= LSU_FINISH;
                    end
                end

                LSU_FINISH: begin
                    lsu_done <= 1'b1;
                    lsu_busy <= 1'b0;
                    state    <= LSU_IDLE;
                end
            endcase
        end
    end

endmodule
