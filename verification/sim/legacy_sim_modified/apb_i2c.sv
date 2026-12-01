`timescale 1ns/1ns

// Copyright 2017 ETH Zurich and University of Bologna.
// Copyright and related rights are licensed under the Solderpad Hardware
// License, Version 0.51 (the “License”); you may not use this file except in
// compliance with the License.  You may obtain a copy of the License at
// http://solderpad.org/licenses/SHL-0.51. Unless required by applicable law
// or agreed to in writing, software, hardware and materials distributed under
// this License is distributed on an “AS IS” BASIS, WITHOUT WARRANTIES OR
// CONDITIONS OF ANY KIND, either express or implied. See the License for the
// specific language governing permissions and limitations under the License.

// Evolution History (FU3 modifications):
// -----------------------------------------------------------------------------
// Date         Version    Author           Description
// 2026-10-28   0.1        Phuong Le        Add FIFO DMA request/clear control.
// 2026-10-28   0.2        Phuong Le        Separate DMA FSM state and next-state logic.
// 2026-11-03   0.3        Phuong Le        Add push-pull UFm Master-write mode and pad mux.
// 2026-11-18   0.4        Claude           Add automatic Master burst (BURST register), NACK status flags, and overflow/command-error flags.

/////////////////////////////////////////////////////////////////////
////                                                             ////
////  WISHBONE rev.B2 compliant I2C Master controller defines    ////
////                                                             ////
////                                                             ////
////  Author: Richard Herveille                                  ////
////          richard@asics.ws                                   ////
////          www.asics.ws                                       ////
////                                                             ////
////  Downloaded from: http://www.opencores.org/projects/i2c/    ////
////                                                             ////
/////////////////////////////////////////////////////////////////////
////                                                             ////
//// Copyright (C) 2001 Richard Herveille                        ////
////                    richard@asics.ws                         ////
////                                                             ////
//// This source file may be used and distributed without        ////
//// restriction provided that this copyright statement is not   ////
//// removed from the file and that any derivative work contains ////
//// the original copyright notice and the associated disclaimer.////
////                                                             ////
////     THIS SOFTWARE IS PROVIDED ``AS IS'' AND WITHOUT ANY     ////
//// EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED   ////
//// TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS   ////
//// FOR A PARTICULAR PURPOSE. IN NO EVENT SHALL THE AUTHOR      ////
//// OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,         ////
//// INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES    ////
//// (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE   ////
//// GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR        ////
//// BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF  ////
//// LIABILITY, WHETHER IN  CONTRACT, STRICT LIABILITY, OR TORT  ////
//// (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT  ////
//// OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE         ////
//// POSSIBILITY OF SUCH DAMAGE.                                 ////
////                                                             ////
/////////////////////////////////////////////////////////////////////

//  CVS Log
//
//  $Id: i2c_master_defines.v,v 1.3 2001-11-05 11:59:25 rherveille Exp $
//
//  $Date: 2001-11-05 11:59:25 $
//  $Revision: 1.3 $
//  $Author: rherveille $
//  $Locker:  $
//  $State: Exp $
//
// Change History:
//               $Log: not supported by cvs2svn $


// I2C registers wishbone addresses

// bitcontroller states
`define I2C_CMD_NOP   4'b0000
`define I2C_CMD_START 4'b0001
`define I2C_CMD_STOP  4'b0010
`define I2C_CMD_WRITE 4'b0100
`define I2C_CMD_READ  4'b1000



`define REG_CLK_PRESCALER 5'h00 //BASEADDR+0x00
`define REG_CTRL          5'h01 //BASEADDR+0x04
`define REG_RX            5'h02 //BASEADDR+0x08
`define REG_STATUS        5'h03 //BASEADDR+0x0C
`define REG_TX            5'h04 //BASEADDR+0x10
`define REG_CMD           5'h05 //BASEADDR+0x14
`define REG_TLOW          5'h06 //BASEADDR+0x18
`define REG_THIGH         5'h07 //BASEADDR+0x1C
`define REG_THD_STA       5'h08 //BASEADDR+0x20
`define REG_TSU_STA       5'h09 //BASEADDR+0x24
`define REG_THD_DAT       5'h0a //BASEADDR+0x28
`define REG_TSU_STO       5'h0b //BASEADDR+0x2C
`define REG_TBUF          5'h0c //BASEADDR+0x30
`define REG_TSP           5'h0d //BASEADDR+0x34
`define REG_SLAVE_ADDR    5'h0e //BASEADDR+0x38
`define REG_SLAVE_CTRL    5'h0f //BASEADDR+0x3C
`define REG_SLAVE_STATUS  5'h10 //BASEADDR+0x40
`define REG_TX_FIFO_CTRL  5'h11 //BASEADDR+0x44
`define REG_RX_FIFO_CTRL  5'h12 //BASEADDR+0x48
`define REG_FIFO_STATUS   5'h13 //BASEADDR+0x4C
`define REG_CLKS          5'h14 //BASEADDR+0x50
`define REG_BURST         5'h15 //BASEADDR+0x54

module apb_i2c
#(
    parameter APB_ADDR_WIDTH = 16  //APB slaves are 4KB by default
)
(
    input  logic                      HCLK,
    input  logic                      HRESETn,
    input  logic [APB_ADDR_WIDTH-1:0] PADDR,
    input  logic               [31:0] PWDATA,
    input  logic                      PWRITE,
    input  logic                      PSEL,
    input  logic                      PENABLE,
    output logic               [31:0] PRDATA,
    output logic                      PREADY,
    output logic                      PSLVERR,
    output logic                      interrupt_o,
    input  logic                      dma_tx_clr_i,
    input  logic                      dma_rx_clr_i,
    output logic                      dma_tx_req_o,
    output logic                      dma_rx_req_o,
    input  logic                      scl_pad_i,
    output logic                      scl_pad_o,
    output logic                      scl_padoen_o,
    input  logic                      sda_pad_i,
    output logic                      sda_pad_o,
    output logic                      sda_padoen_o
);

    //
    // variable declarations
    //

    logic  [4:0] s_apb_addr;

    // registers
    reg  [15:0] r_pre; // clock prescale register
    reg  [ 7:0] r_ctrl;  // control register
    reg  [ 7:0] r_tx;  // transmit register
    wire [ 7:0] s_master_rx; // master receive register
    wire [ 7:0] s_slave_rx;  // slave receive register
    reg  [ 7:0] r_cmd;   // command register
    wire [ 7:0] s_status;   // status register
    reg  [15:0] r_tlow;   // programmable SCL low period
    reg  [15:0] r_thigh;  // programmable SCL high period
    reg  [15:0] r_thd_sta; // programmable START hold period
    reg  [15:0] r_tsu_sta; // programmable repeated-START setup period
    reg  [15:0] r_thd_dat; // programmable data hold period
    reg  [15:0] r_tsu_sto; // programmable STOP setup period
    reg  [15:0] r_tbuf;    // programmable bus-free period
    reg  [15:0] r_tsp;     // programmable input spike-filter period
    reg  [ 9:0] r_slave_addr; // programmable 7-bit or 10-bit slave address
    reg  [ 7:0] r_slave_ctrl; // [4] dual, [3] 10-bit, [2] GC, [1] stretch, [0] enable
    reg  [ 9:0] r_slave_status; // slave live and sticky status
    reg  [ 7:0] r_tx_fifo_ctrl; // [7:4] watermark, [2] DMA, [1] flush, [0] enable
    reg  [ 7:0] r_rx_fifo_ctrl; // [7:4] watermark, [2] DMA, [1] flush, [0] enable
    reg  [31:0] r_clks; // free-running functional-clock status counter
    reg         slave_tx_valid; // TX register contains unconsumed slave data
    reg         master_owner; // local master owns the bus transaction
    reg         rx_source_slave; // most recently completed RX source

    // Shared 8-byte FIFOs. When disabled, the legacy single-byte TX/RX
    // programming model remains active.
    reg  [ 7:0] tx_fifo_mem [0:7];
    reg  [ 7:0] rx_fifo_mem [0:7];
    reg  [ 2:0] tx_fifo_wr_ptr;
    reg  [ 2:0] tx_fifo_rd_ptr;
    reg  [ 2:0] rx_fifo_wr_ptr;
    reg  [ 2:0] rx_fifo_rd_ptr;
    reg  [ 3:0] tx_fifo_count;
    reg  [ 3:0] rx_fifo_count;
    reg  [ 7:0] rx_fifo_read_data;
    reg         tx_watermark_d;
    reg         rx_watermark_d;

    // Master burst: one read or write command transfers r_burst bytes. The
    // counter holds the bytes left including the current one. The flags are
    // sticky status bits that are cleared by the interrupt acknowledge.
    reg  [ 7:0] r_burst;       // programmed burst length, 0 = one byte per command
    reg  [ 7:0] r_burst_left;  // bytes of the running or aborted burst not yet completed
    reg         r_burst_run;   // a burst is running
    reg         r_burst_abort; // the last burst was aborted by a not acknowledged byte
    reg         r_addr_phase;  // the byte after a START is in progress
    reg         r_addr_nack;   // address byte not acknowledged
    reg         r_data_nack;   // data byte not acknowledged
    reg         r_cmd_err;     // write command ignored because the TX FIFO is empty
    reg         r_tx_ovf;      // TX write dropped because the TX FIFO is full
    reg         r_rx_ovf;      // received byte dropped because the RX FIFO is full

    // done signal: command completed, clear command register
    wire s_done;

    // core enable signal
    wire s_core_en;
    wire s_ien;
    wire s_timing_en;
    wire s_ufm_mode;
    wire s_slave_mode_en;
    wire s_dual_role_en;
    wire s_slave_en;
    wire s_master_en;

    // status register signals
    wire s_irxack;
    reg  rxack;       // received aknowledge from slave
    reg  tip;         // transfer in progress
    reg  irq_flag;    // interrupt pending flag
    wire i2c_busy;    // bus busy (start signal detected)
    wire i2c_al;      // i2c bus arbitration lost
    wire master_done;
    wire master_busy;
    wire master_al;
    wire ufm_done;
    wire ufm_busy;
    wire ufm_scl_o;
    wire ufm_sda_o;
    reg  al;          // status register arbitration lost bit
    wire scl_filtered;
    wire sda_filtered;
    wire master_scl_o;
    wire master_scl_oen;
    wire master_sda_o;
    wire master_sda_oen;
    wire slave_scl_oen;
    wire slave_sda_oen;
    wire slave_addressed;
    wire slave_direction;
    wire slave_address_match_pulse;
    wire slave_general_call_pulse;
    wire slave_addr_10_match_pulse;
    wire slave_rx_valid_pulse;
    wire slave_tx_done_pulse;
    wire slave_stop_pulse;
    wire slave_master_nack_pulse;
    wire slave_tx_load_pulse;
    wire slave_stretch_pulse;
    wire slave_stretch_active;
    wire slave_irq_pulse;
    wire slave_status_write;
    wire apb_tx_write;
    wire apb_rx_read_setup;
    wire apb_rx_read;
    wire tx_fifo_en;
    wire rx_fifo_en;
    wire tx_fifo_flush;
    wire rx_fifo_flush;
    wire tx_fifo_empty;
    wire tx_fifo_full;
    wire rx_fifo_empty;
    wire rx_fifo_full;
    wire tx_fifo_push;
    wire tx_fifo_pop;
    wire rx_fifo_push;
    wire rx_fifo_pop;
    wire [7:0] tx_fifo_data;
    wire [7:0] rx_fifo_data;
    wire [7:0] tx_data_path;
    wire       slave_tx_data_valid;
    wire       slave_rx_pending;
    wire       tx_watermark;
    wire       rx_watermark;
    wire       tx_fifo_flush_apb;
    wire       burst_flush_tx;
    wire       cmd_apb_write;
    wire       burst_start;
    wire       burst_more;
    wire       burst_abort;
    wire       burst_cont;
    wire       burst_stall;
    wire       burst_rd_run;
    wire       burst_ack_wr;
    wire       s_done_irq;
    wire       cmd_err_pulse;
    wire       tx_drop;
    wire       rx_drop;
    wire       fifo_irq_pulse;
    wire       master_cmd_blocked;
    wire [15:0] fifo_status;
    logic [1:0] dma_tx_clr_sync;
    logic [1:0] dma_rx_clr_sync;
    logic [1:0] dma_tx_state;
    logic [1:0] dma_rx_state;
    logic [1:0] dma_tx_next_state;
    logic [1:0] dma_rx_next_state;
    wire dma_tx_enable;
    wire dma_rx_enable;
    wire dma_tx_level;
    wire dma_rx_level;

    localparam logic [1:0] DMA_IDLE = 2'd0;
    localparam logic [1:0] DMA_REQ  = 2'd1;
    localparam logic [1:0] DMA_WAIT = 2'd2;

    //
    // module body
    //

    assign s_apb_addr = PADDR[6:2];

    // Software samples CLKS twice using an independent system timebase. A
    // changing value proves that HCLK is running; an unchanged value, or an
    // unexpected delta, indicates a stopped or incorrect functional clock.
    // The counter runs independently of CTRL.EN and naturally wraps around.
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            r_clks <= 32'h00000000;
        else
            r_clks <= r_clks + 32'd1;
    end

    always_ff @ (posedge HCLK, negedge HRESETn)
    begin
        if(~HRESETn)
        begin
            r_pre  <= '0;
            r_ctrl <= '0;
            r_tx   <= '0;
            r_tlow <= '0;
            r_thigh <= '0;
            r_thd_sta <= '0;
            r_tsu_sta <= '0;
            r_thd_dat <= '0;
            r_tsu_sto <= '0;
            r_tbuf <= '0;
            r_tsp <= '0;
            r_slave_addr <= '0;
            r_slave_ctrl <= '0;
            r_tx_fifo_ctrl <= '0;
            r_rx_fifo_ctrl <= '0;
            r_burst <= '0;
        end
        else if (PSEL && PENABLE && PWRITE)
        begin
            case (s_apb_addr)
                `REG_CLK_PRESCALER:
                    r_pre <= PWDATA[15:0];
                `REG_CTRL:
                    // UFm pad-drive mode may change only while disabled.
                    r_ctrl <= {PWDATA[7:5],
                               (r_ctrl[7] ? r_ctrl[4] : PWDATA[4]),
                               PWDATA[3:0]};
                `REG_TX:
                    r_tx <= PWDATA[7:0];
                `REG_TLOW:
                    r_tlow <= PWDATA[15:0];
                `REG_THIGH:
                    r_thigh <= PWDATA[15:0];
                `REG_THD_STA:
                    r_thd_sta <= PWDATA[15:0];
                `REG_TSU_STA:
                    r_tsu_sta <= PWDATA[15:0];
                `REG_THD_DAT:
                    r_thd_dat <= PWDATA[15:0];
                `REG_TSU_STO:
                    r_tsu_sto <= PWDATA[15:0];
                `REG_TBUF:
                    r_tbuf <= PWDATA[15:0];
                `REG_TSP:
                    r_tsp <= PWDATA[15:0];
                `REG_SLAVE_ADDR:
                    r_slave_addr <= PWDATA[9:0];
                `REG_SLAVE_CTRL:
                    r_slave_ctrl <= {3'h0, PWDATA[4:0]};
                `REG_TX_FIFO_CTRL:
                    r_tx_fifo_ctrl <= {
                        (PWDATA[7:4] > 4'd8) ? 4'd8 : PWDATA[7:4],
                        1'b0, PWDATA[2], 1'b0, PWDATA[0]
                    };
                `REG_RX_FIFO_CTRL:
                    r_rx_fifo_ctrl <= {
                        (PWDATA[7:4] > 4'd8) ? 4'd8 : PWDATA[7:4],
                        1'b0, PWDATA[2], 1'b0, PWDATA[0]
                    };
                `REG_BURST:
                    r_burst <= PWDATA[7:0];
                default:
                    ;
            endcase
        end
    end

    // Command writes have priority over command completion. Otherwise, clear
    // the command bits when the transfer completes or arbitration is lost,
    // preserve the ACK control bit, and clear the reserved and IRQ_ACK bits.
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            r_cmd <= '0;
        else if (PSEL && PENABLE && PWRITE &&
                 (s_apb_addr == `REG_CMD) && s_core_en && !burst_ack_wr)
            r_cmd <= s_ufm_mode ?
                     ((master_cmd_blocked || PWDATA[5] ||
                       (!PWDATA[4] && (PWDATA[7] || !PWDATA[6]))) ?
                      {4'h0, 1'b0, 2'b0, PWDATA[0]} :
                      {PWDATA[7:6], 1'b0, PWDATA[4],
                       3'b000, PWDATA[0]}) :
                     s_master_en ?
                     (master_cmd_blocked ?
                      {4'h0, PWDATA[3], 2'b0, PWDATA[0]} : PWDATA[7:0]) :
                     {4'h0, PWDATA[3], 2'b0, PWDATA[0]};
        else if (!s_master_en && !s_ufm_mode)
            r_cmd <= {4'h0, r_cmd[3], 3'b000};
        else if (burst_abort && r_cmd[6])
            // A not acknowledged byte aborts the burst; only the requested
            // STOP is issued. A CMD write without START, STOP, RD and WR bits
            // during a burst changes only ACK and the interrupt acknowledge.
            r_cmd <= {1'b0, 1'b1, 2'b00, burst_ack_wr ? PWDATA[3] : r_cmd[3],
                      2'b00, burst_ack_wr & PWDATA[0]};
        else if (burst_cont)
            // The burst continues: keep RD, WR and STO, clear START.
            r_cmd <= {1'b0, r_cmd[6:4], burst_ack_wr ? PWDATA[3] : r_cmd[3],
                      2'b00, burst_ack_wr & PWDATA[0]};
        else
            r_cmd <= {
                (s_done || i2c_al) ? 4'h0 : r_cmd[7:4],
                burst_ack_wr ? PWDATA[3] : r_cmd[3],
                2'b0,
                burst_ack_wr & PWDATA[0]
            };
    end

    always_comb
    begin
        case (s_apb_addr)
            `REG_CLK_PRESCALER:
                PRDATA = {16'h0,r_pre};
            `REG_CTRL:
                PRDATA = {24'h0,r_ctrl};
            `REG_RX:
                if (rx_fifo_en)
                    PRDATA = {24'h0,
                              apb_rx_read ? rx_fifo_read_data :
                              (rx_fifo_empty ? 8'h00 : rx_fifo_data)};
                else
                    PRDATA = {24'h0,
                              (r_slave_ctrl[0] &&
                               (!r_slave_ctrl[4] || rx_source_slave)) ?
                              s_slave_rx : s_master_rx};
            `REG_STATUS: 
                PRDATA = {24'h0,s_status};
            `REG_TX:    
                PRDATA = {24'h0,r_tx};
            `REG_CMD:
                PRDATA = {24'h0,r_cmd};
            `REG_TLOW:
                PRDATA = {16'h0,r_tlow};
            `REG_THIGH:
                PRDATA = {16'h0,r_thigh};
            `REG_THD_STA:
                PRDATA = {16'h0,r_thd_sta};
            `REG_TSU_STA:
                PRDATA = {16'h0,r_tsu_sta};
            `REG_THD_DAT:
                PRDATA = {16'h0,r_thd_dat};
            `REG_TSU_STO:
                PRDATA = {16'h0,r_tsu_sto};
            `REG_TBUF:
                PRDATA = {16'h0,r_tbuf};
            `REG_TSP:
                PRDATA = {16'h0,r_tsp};
            `REG_SLAVE_ADDR:
                PRDATA = {22'h0, r_slave_addr};
            `REG_SLAVE_CTRL:
                PRDATA = {24'h0, r_slave_ctrl};
            `REG_SLAVE_STATUS:
                PRDATA = {22'h0, r_slave_status};
            `REG_TX_FIFO_CTRL:
                PRDATA = {24'h0, r_tx_fifo_ctrl};
            `REG_RX_FIFO_CTRL:
                PRDATA = {24'h0, r_rx_fifo_ctrl};
            `REG_FIFO_STATUS:
                PRDATA = {16'h0, fifo_status};
            `REG_CLKS:
                PRDATA = r_clks;
            `REG_BURST:
                PRDATA = {14'h0, r_burst_abort, r_burst_run,
                          r_burst_left, r_burst};
            default:
                PRDATA = 'h0;
        endcase
    end

    // decode command register
    wire sta  = r_cmd[7];
    wire sto  = r_cmd[6];
    wire rd   = r_cmd[5];
    wire wr   = r_cmd[4];
    wire ack  = r_cmd[3];
    wire iack = r_cmd[0];

    assign apb_tx_write = PSEL && PENABLE && PWRITE &&
                          (s_apb_addr == `REG_TX);
    assign apb_rx_read_setup = PSEL && !PENABLE && !PWRITE &&
                               (s_apb_addr == `REG_RX);
    assign apb_rx_read = PSEL && PENABLE && !PWRITE &&
                         (s_apb_addr == `REG_RX);

    assign tx_fifo_en = r_tx_fifo_ctrl[0];
    assign rx_fifo_en = r_rx_fifo_ctrl[0];
    assign tx_fifo_flush_apb = PSEL && PENABLE && PWRITE &&
                           (s_apb_addr == `REG_TX_FIFO_CTRL) && PWDATA[1];
    // A burst abort also flushes the TX FIFO so that unsent bytes cannot
    // leak into the next transfer.
    assign tx_fifo_flush = tx_fifo_flush_apb || burst_flush_tx;
    assign rx_fifo_flush = PSEL && PENABLE && PWRITE &&
                           (s_apb_addr == `REG_RX_FIFO_CTRL) && PWDATA[1];
    assign tx_fifo_empty = (tx_fifo_count == 4'd0);
    assign tx_fifo_full = (tx_fifo_count == 4'd8);
    assign rx_fifo_empty = (rx_fifo_count == 4'd0);
    assign rx_fifo_full = (rx_fifo_count == 4'd8);
    assign tx_fifo_data = tx_fifo_mem[tx_fifo_rd_ptr];
    assign rx_fifo_data = rx_fifo_mem[rx_fifo_rd_ptr];
    assign tx_data_path = tx_fifo_en ? tx_fifo_data : r_tx;
    assign slave_tx_data_valid = tx_fifo_en ? !tx_fifo_empty :
                                                  slave_tx_valid;
    assign slave_rx_pending = rx_fifo_en ? rx_fifo_full :
                                              r_slave_status[7];

    assign tx_fifo_push = tx_fifo_en && apb_tx_write && !tx_fifo_full;
    assign tx_fifo_pop = tx_fifo_en && !tx_fifo_empty &&
                         (((s_master_en || s_ufm_mode) && s_done && wr) ||
                          (s_slave_en && slave_tx_load_pulse));
    assign rx_fifo_push = rx_fifo_en && !rx_fifo_full &&
                          (slave_rx_valid_pulse ||
                           (s_master_en && s_done && rd));
    assign rx_fifo_pop = rx_fifo_en && !rx_fifo_empty && apb_rx_read;

    assign tx_watermark = tx_fifo_en &&
                          (tx_fifo_count <= r_tx_fifo_ctrl[7:4]);
    assign rx_watermark = rx_fifo_en && !rx_fifo_empty &&
                          (rx_fifo_count >= r_rx_fifo_ctrl[7:4]);

    // DMA transfers one FIFO byte through the existing APB TX/RX address.
    // CLR acknowledges a completed APB beat; it never pushes or pops a FIFO.
    assign dma_tx_enable = s_core_en && tx_fifo_en && r_tx_fifo_ctrl[2];
    assign dma_rx_enable = s_core_en && rx_fifo_en && r_rx_fifo_ctrl[2];
    assign dma_tx_level = !tx_fifo_full &&
                          (tx_fifo_count <= r_tx_fifo_ctrl[7:4]);
    assign dma_rx_level = !rx_fifo_empty &&
                          (rx_fifo_count >= r_rx_fifo_ctrl[7:4]);
    assign dma_tx_req_o = dma_tx_enable && (dma_tx_state == DMA_REQ);
    assign dma_rx_req_o = dma_rx_enable && (dma_rx_state == DMA_REQ);

    always_comb begin
        dma_tx_next_state = dma_tx_state;
        if (!dma_tx_enable || tx_fifo_flush) begin
            dma_tx_next_state = DMA_IDLE;
        end else begin
            case (dma_tx_state)
                DMA_IDLE: if (!dma_tx_clr_sync[1] && dma_tx_level)
                              dma_tx_next_state = DMA_REQ;
                DMA_REQ:  if (dma_tx_clr_sync[1])
                              dma_tx_next_state = DMA_WAIT;
                DMA_WAIT: if (!dma_tx_clr_sync[1])
                              dma_tx_next_state = DMA_IDLE;
                default:  dma_tx_next_state = DMA_IDLE;
            endcase
        end
    end

    always_comb begin
        dma_rx_next_state = dma_rx_state;
        if (!dma_rx_enable || rx_fifo_flush) begin
            dma_rx_next_state = DMA_IDLE;
        end else begin
            case (dma_rx_state)
                DMA_IDLE: if (!dma_rx_clr_sync[1] && dma_rx_level)
                              dma_rx_next_state = DMA_REQ;
                DMA_REQ:  if (dma_rx_clr_sync[1])
                              dma_rx_next_state = DMA_WAIT;
                DMA_WAIT: if (!dma_rx_clr_sync[1])
                              dma_rx_next_state = DMA_IDLE;
                default:  dma_rx_next_state = DMA_IDLE;
            endcase
        end
    end

    always_ff @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            dma_tx_clr_sync <= 2'b00;
            dma_rx_clr_sync <= 2'b00;
            dma_tx_state <= DMA_IDLE;
            dma_rx_state <= DMA_IDLE;
        end else begin
            dma_tx_clr_sync <= {dma_tx_clr_sync[0], dma_tx_clr_i};
            dma_rx_clr_sync <= {dma_rx_clr_sync[0], dma_rx_clr_i};
            dma_tx_state <= dma_tx_next_state;
            dma_rx_state <= dma_rx_next_state;
        end
    end
    assign fifo_irq_pulse = (tx_watermark && !tx_watermark_d) ||
                            (rx_watermark && !rx_watermark_d);

    assign fifo_status[3:0] = tx_fifo_count;
    assign fifo_status[4] = tx_fifo_empty;
    assign fifo_status[5] = tx_fifo_full;
    assign fifo_status[6] = tx_watermark;
    assign fifo_status[7] = r_tx_ovf;
    assign fifo_status[11:8] = rx_fifo_count;
    assign fifo_status[12] = rx_fifo_empty;
    assign fifo_status[13] = rx_fifo_full;
    assign fifo_status[14] = rx_watermark;
    assign fifo_status[15] = r_rx_ovf;

    // A Master WRITE command requires one queued byte while TX FIFO mode is
    // enabled. An empty-FIFO command is ignored to prevent stale data use.
    assign master_cmd_blocked = tx_fifo_en && PWDATA[4] && tx_fifo_empty;

    // decode control register
    assign s_core_en = r_ctrl[7];
    assign s_ien     = r_ctrl[6];
    assign s_timing_en = r_ctrl[5];
    assign s_ufm_mode = s_core_en && r_ctrl[4];
    assign s_slave_mode_en = s_core_en && r_slave_ctrl[0];
    assign s_dual_role_en = r_slave_ctrl[4];
    assign s_master_en = s_core_en && !s_ufm_mode &&
                         (!r_slave_ctrl[0] || s_dual_role_en);
    assign s_slave_en = s_slave_mode_en && !s_ufm_mode &&
                        !(s_dual_role_en && master_owner);
    assign s_done = s_ufm_mode ? ufm_done : master_done;
    assign i2c_busy = s_ufm_mode ? ufm_busy : master_busy;
    assign i2c_al = s_ufm_mode ? 1'b0 : master_al;

    // Master burst. With r_burst different from zero, a read or write command
    // transfers r_burst bytes without further command writes: the command bits
    // stay set, a read byte is acknowledged except the last one, STOP is sent
    // only after the last byte, and one interrupt is raised at the end. The
    // burst needs the matching FIFO and waits (SCL low) while the TX FIFO is
    // empty or the RX FIFO is full. A not acknowledged write byte aborts the
    // burst, flushes the TX FIFO and sends the requested STOP. Any CMD write
    // ends a running burst, except a write without START, STOP, RD and WR
    // bits, which only changes ACK and the interrupt acknowledge so that an
    // interrupt can be acknowledged while the burst runs. With r_burst equal
    // to zero all terms are inactive.
    assign cmd_apb_write = PSEL && PENABLE && PWRITE &&
                           (s_apb_addr == `REG_CMD) && s_core_en;
    assign burst_ack_wr  = cmd_apb_write && r_burst_run && !(|PWDATA[7:4]);
    assign burst_start   = cmd_apb_write && s_master_en && !master_cmd_blocked &&
                           (r_burst != 8'd0) &&
                           (PWDATA[5] ? rx_fifo_en : (PWDATA[4] && tx_fifo_en));
    assign burst_more    = r_burst_run && (r_burst_left > 8'd1);
    assign burst_abort   = burst_more && wr && s_done && s_irxack;
    assign burst_cont    = burst_more && s_done && !(wr && s_irxack);
    assign burst_stall   = r_burst_run && (rd ? rx_fifo_full :
                                           (wr && tx_fifo_empty));
    assign burst_rd_run  = r_burst_run && rd;
    assign burst_flush_tx = burst_abort && tx_fifo_en;
    assign s_done_irq    = s_done && !burst_cont && !(burst_abort && sto);

    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
        begin
            r_burst_run  <= 1'b0;
            r_burst_left <= 8'd0;
        end
        else if (cmd_apb_write && !burst_ack_wr)
        begin
            r_burst_run  <= burst_start;
            r_burst_left <= burst_start ? r_burst : 8'd0;
        end
        else if (!s_master_en || i2c_al)
        begin
            r_burst_run  <= 1'b0;
            r_burst_left <= 8'd0;
        end
        else if (r_burst_run && s_done)
        begin
            r_burst_left <= r_burst_left - 8'd1;
            r_burst_run  <= burst_cont;
        end
    end

    // Sticky status flags. NACK flags and the command error clear with the
    // interrupt acknowledge; the NACK flags also clear when a command with
    // START is written, as the arbitration-lost flag does. The overflow flags
    // clear with the interrupt acknowledge or with the flush of their FIFO.
    assign cmd_err_pulse = cmd_apb_write && (s_master_en || s_ufm_mode) &&
                           master_cmd_blocked;
    assign tx_drop = tx_fifo_en && apb_tx_write && tx_fifo_full;
    assign rx_drop = rx_fifo_en && rx_fifo_full &&
                     (slave_rx_valid_pulse || (s_master_en && s_done && rd));

    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
        begin
            r_addr_phase <= 1'b0;
            r_burst_abort <= 1'b0;
            r_addr_nack  <= 1'b0;
            r_data_nack  <= 1'b0;
            r_cmd_err    <= 1'b0;
            r_tx_ovf     <= 1'b0;
            r_rx_ovf     <= 1'b0;
        end
        else
        begin
            if (cmd_apb_write && PWDATA[7] && !master_cmd_blocked)
                r_addr_phase <= 1'b1;
            else if (s_done)
                r_addr_phase <= 1'b0;
            r_burst_abort <= burst_abort | (r_burst_abort & ~(iack | burst_start));
            r_addr_nack <= (s_master_en && s_done && wr && s_irxack && r_addr_phase) |
                           (r_addr_nack & ~(iack | sta));
            r_data_nack <= (s_master_en && s_done && wr && s_irxack && !r_addr_phase) |
                           (r_data_nack & ~(iack | sta));
            r_cmd_err   <= cmd_err_pulse |
                           (r_cmd_err & ~(iack |
                            (cmd_apb_write && PWDATA[4] && !master_cmd_blocked)));
            r_tx_ovf    <= tx_drop | (r_tx_ovf & ~(iack | tx_fifo_flush_apb));
            r_rx_ovf    <= rx_drop | (r_rx_ovf & ~(iack | rx_fifo_flush));
        end
    end

    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
        begin
            tx_fifo_wr_ptr <= 3'd0;
            tx_fifo_rd_ptr <= 3'd0;
            tx_fifo_count <= 4'd0;
        end
        else if (tx_fifo_flush)
        begin
            tx_fifo_wr_ptr <= 3'd0;
            tx_fifo_rd_ptr <= 3'd0;
            tx_fifo_count <= 4'd0;
        end
        else
        begin
            if (tx_fifo_push)
                tx_fifo_wr_ptr <= tx_fifo_wr_ptr + 3'd1;
            if (tx_fifo_pop)
                tx_fifo_rd_ptr <= tx_fifo_rd_ptr + 3'd1;

            case ({tx_fifo_push, tx_fifo_pop})
                2'b10: tx_fifo_count <= tx_fifo_count + 4'd1;
                2'b01: tx_fifo_count <= tx_fifo_count - 4'd1;
                default: tx_fifo_count <= tx_fifo_count;
            endcase
        end
    end

    // FIFO storage is intentionally not reset. Empty level and pointers make
    // stale entries inaccessible after reset; keeping memory writes outside
    // the asynchronous-reset block avoids using reset as a memory enable.
    always_ff @(posedge HCLK)
    begin
        if (tx_fifo_push)
            tx_fifo_mem[tx_fifo_wr_ptr] <= PWDATA[7:0];
    end

    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
        begin
            rx_fifo_wr_ptr <= 3'd0;
            rx_fifo_rd_ptr <= 3'd0;
            rx_fifo_count <= 4'd0;
            rx_fifo_read_data <= 8'h00;
        end
        else if (rx_fifo_flush)
        begin
            rx_fifo_wr_ptr <= 3'd0;
            rx_fifo_rd_ptr <= 3'd0;
            rx_fifo_count <= 4'd0;
            rx_fifo_read_data <= 8'h00;
        end
        else
        begin
            if (apb_rx_read_setup && rx_fifo_en)
                rx_fifo_read_data <= rx_fifo_empty ? 8'h00 : rx_fifo_data;

            if (rx_fifo_push)
                rx_fifo_wr_ptr <= rx_fifo_wr_ptr + 3'd1;
            if (rx_fifo_pop)
                rx_fifo_rd_ptr <= rx_fifo_rd_ptr + 3'd1;

            case ({rx_fifo_push, rx_fifo_pop})
                2'b10: rx_fifo_count <= rx_fifo_count + 4'd1;
                2'b01: rx_fifo_count <= rx_fifo_count - 4'd1;
                default: rx_fifo_count <= rx_fifo_count;
            endcase
        end
    end

    always_ff @(posedge HCLK)
    begin
        if (rx_fifo_push)
            rx_fifo_mem[rx_fifo_wr_ptr] <= slave_rx_valid_pulse ?
                                           s_slave_rx : s_master_rx;
    end

    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
        begin
            tx_watermark_d <= 1'b0;
            rx_watermark_d <= 1'b0;
        end
        else
        begin
            tx_watermark_d <= tx_watermark;
            rx_watermark_d <= rx_watermark;
        end
    end

    // In dual-role mode, a local master command owns the bus until the
    // transaction ends with STOP, an idle single command, or arbitration
    // loss. While master_owner is set, the slave FSM is held disabled so the
    // IP cannot recognize and acknowledge its own transmitted address.
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            master_owner <= 1'b0;
        else if (!s_master_en)
            master_owner <= 1'b0;
        else if (PSEL && PENABLE && PWRITE &&
                 (s_apb_addr == `REG_CMD) && (|PWDATA[7:4]) &&
                 !master_cmd_blocked)
            master_owner <= 1'b1;
        else if (i2c_al ||
                 (s_done_irq && (r_cmd[6] || !i2c_busy)))
            master_owner <= 1'b0;
    end

    // RX remains software-compatible in single-role modes. In dual-role
    // mode it returns the most recently completed Master or Slave RX byte.
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            rx_source_slave <= 1'b0;
        else if (slave_rx_valid_pulse)
            rx_source_slave <= 1'b1;
        else if (s_done && rd && s_master_en)
            rx_source_slave <= 1'b0;
    end

    // A TX write while slave mode is active provides one byte to the slave
    // transmitter. The byte is consumed when it is loaded into the shift
    // register. With stretching enabled, SCL remains low until this flag is
    // set for a pending slave-read transfer.
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            slave_tx_valid <= 1'b0;
        else if (!s_slave_mode_en)
            slave_tx_valid <= 1'b0;
        else if (!tx_fifo_en && PSEL && PENABLE && PWRITE &&
                 (s_apb_addr == `REG_TX))
            slave_tx_valid <= 1'b1;
        else if (slave_tx_load_pulse)
            slave_tx_valid <= 1'b0;
    end

    // Shared synchronized/filter input path for the master controller and the
    // future slave controller. Raw pad inputs do not feed protocol FSMs.
    i2c_input_filter input_filter
    (
            .clk          ( HCLK         ),
            .nReset       ( HRESETn      ),
            .ena          ( s_core_en    ),
            .timing_en    ( s_timing_en  ),
            .clk_cnt      ( r_pre        ),
            .t_sp_cnt     ( r_tsp        ),
            .scl_i        ( scl_pad_i    ),
            .sda_i        ( sda_pad_i    ),
            .scl_filtered ( scl_filtered ),
            .sda_filtered ( sda_filtered )
    );

    // hookup byte controller block
    i2c_master_byte_ctrl byte_controller 
    (
            .clk      ( HCLK         ),
            .nReset   ( HRESETn      ),
            .ena      ( s_master_en  ),
            .clk_cnt  ( r_pre        ),
            .timing_en( s_timing_en  ),
            .t_low_cnt( r_tlow       ),
            .t_high_cnt( r_thigh     ),
            .t_hd_sta_cnt( r_thd_sta ),
            .t_su_sta_cnt( r_tsu_sta ),
            .t_hd_dat_cnt( r_thd_dat ),
            .t_su_sto_cnt( r_tsu_sto ),
            .t_buf_cnt( r_tbuf       ),
            .start    ( sta          ),
            .stop     ( sto && !burst_more && !burst_stall ),
            .read     ( rd && !burst_stall ),
            .write    ( wr && !burst_stall ),
            .ack_in   ( burst_rd_run ?
                        (!burst_more && (sto || ack)) : ack ),
            .din      ( tx_data_path ),
            .cmd_ack  ( master_done  ),
            .ack_out  ( s_irxack     ),
            .dout     ( s_master_rx  ),
            .i2c_busy ( master_busy  ),
            .i2c_al   ( master_al    ),
            .scl_i    ( scl_filtered ),
            .scl_o    ( master_scl_o ),
            .scl_oen  ( master_scl_oen ),
            .sda_i    ( sda_filtered ),
            .sda_o    ( master_sda_o ),
            .sda_oen  ( master_sda_oen )
    );

    // UFm is a separate, unidirectional push-pull Master path. The legacy
    // byte/bit controller and Slave controller are disabled while it runs.
    i2c_ufm_ctrl ufm_controller (
            .clk          ( HCLK        ),
            .nreset       ( HRESETn     ),
            .ena          ( s_ufm_mode ),
            .cmd_start    ( sta         ),
            .cmd_stop     ( sto         ),
            .cmd_write    ( wr          ),
            .tx_data      ( tx_data_path ),
            .t_low_cnt    ( r_tlow      ),
            .t_high_cnt   ( r_thigh     ),
            .t_hd_sta_cnt ( r_thd_sta   ),
            .t_su_sta_cnt ( r_tsu_sta   ),
            .t_hd_dat_cnt ( r_thd_dat   ),
            .t_su_sto_cnt ( r_tsu_sto   ),
            .t_buf_cnt    ( r_tbuf      ),
            .cmd_done     ( ufm_done    ),
            .busy         ( ufm_busy    ),
            .scl_o        ( ufm_scl_o   ),
            .sda_o        ( ufm_sda_o   )
    );

    // The Slave controller observes the shared synchronized/filtered bus. In
    // dual-role mode it is paused only while a local Master transaction owns
    // the bus, then automatically returns to its listening state.
    i2c_slave_ctrl slave_controller
    (
            .clk                 ( HCLK                      ),
            .nReset              ( HRESETn                   ),
            .ena                 ( s_slave_en                ),
            .stretch_en          ( r_slave_ctrl[1]           ),
            .general_call_en     ( r_slave_ctrl[2]           ),
            .addr_10bit_en       ( r_slave_ctrl[3]           ),
            .slave_addr          ( r_slave_addr              ),
            .tx_data             ( tx_data_path              ),
            .tx_valid            ( slave_tx_data_valid       ),
            .rx_pending          ( slave_rx_pending           ),
            .rx_data             ( s_slave_rx                ),
            .scl_i               ( scl_filtered              ),
            .sda_i               ( sda_filtered              ),
            .scl_oen             ( slave_scl_oen              ),
            .sda_oen             ( slave_sda_oen              ),
            .addressed           ( slave_addressed            ),
            .direction           ( slave_direction            ),
            .address_match_pulse ( slave_address_match_pulse  ),
            .general_call_pulse  ( slave_general_call_pulse   ),
            .addr_10_match_pulse ( slave_addr_10_match_pulse  ),
            .rx_valid_pulse      ( slave_rx_valid_pulse       ),
            .tx_done_pulse       ( slave_tx_done_pulse        ),
            .stop_pulse          ( slave_stop_pulse           ),
            .master_nack_pulse   ( slave_master_nack_pulse    ),
            .tx_load_pulse       ( slave_tx_load_pulse        ),
            .stretch_pulse       ( slave_stretch_pulse        )
    );

    assign slave_stretch_active = s_slave_en && !slave_scl_oen;

    assign slave_status_write = PSEL && PENABLE && PWRITE &&
                                (s_apb_addr == `REG_SLAVE_STATUS);
    assign slave_irq_pulse = slave_rx_valid_pulse |
                             slave_tx_done_pulse |
                             slave_stretch_pulse;

    // SLAVE_STATUS contains sticky event flags, live ACTIVE, and last DIR:
    // [9] ADDR_10_MATCH, [8] GC_MATCH,
    // [7] RX_VALID, [6] TX_DONE, [5] STOP_DET, [4] MASTER_NACK,
    // [3] ACTIVE, [2] DIR, [1] ADDR_MATCH, [0] STRETCH_ACTIVE.
    // Sticky event flags are write-one-to-clear.
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            r_slave_status <= 10'h000;
        else
        begin
            r_slave_status[9] <= slave_addr_10_match_pulse |
                (r_slave_status[9] &
                 ~(slave_status_write && PWDATA[9]));
            r_slave_status[8] <= slave_general_call_pulse |
                (r_slave_status[8] &
                 ~(slave_status_write && PWDATA[8]));
            r_slave_status[7] <= slave_rx_valid_pulse |
                (r_slave_status[7] &
                 ~(slave_status_write && PWDATA[7]));
            r_slave_status[6] <= slave_tx_done_pulse |
                (r_slave_status[6] &
                 ~(slave_status_write && PWDATA[6]));
            r_slave_status[5] <= slave_stop_pulse |
                (r_slave_status[5] &
                 ~(slave_status_write && PWDATA[5]));
            r_slave_status[4] <= slave_master_nack_pulse |
                (r_slave_status[4] &
                 ~(slave_status_write && PWDATA[4]));
            r_slave_status[3] <= slave_addressed;
            r_slave_status[2] <= slave_direction;
            r_slave_status[1] <= slave_address_match_pulse |
                (r_slave_status[1] &
                 ~(slave_status_write && PWDATA[1]));
            r_slave_status[0] <= slave_stretch_active;
        end
    end

    // status register block + interrupt request signal
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
        begin
            al       <= 1'b0;
            rxack    <= 1'b0;
            tip      <= 1'b0;
            irq_flag <= 1'b0;
        end
        else
        begin
            al       <= i2c_al | (al & ~sta);
            // UFm has no target ACK; RXACK must not imply one was received.
            rxack    <= s_ufm_mode ? 1'b1 : s_irxack;
            tip      <= (rd | wr);
            irq_flag <= (s_done_irq | i2c_al | slave_irq_pulse |
                         fifo_irq_pulse | rx_drop | cmd_err_pulse |
                         irq_flag) & ~iack;
        end
    end

    // generate interrupt request signals
    always_ff @(posedge HCLK, negedge HRESETn)
    begin
        if (!HRESETn)
            interrupt_o <= 1'b0;
        else
            interrupt_o <= irq_flag && s_ien; // interrupt signal is only generated when IEN (interrupt enable bit is set)
    end
 
    // assign status register bits
    assign s_status[7]   = rxack;
    assign s_status[6]   = i2c_busy;
    assign s_status[5]   = al;
    assign s_status[4]   = r_data_nack;
    assign s_status[3]   = r_addr_nack;
    assign s_status[2]   = r_cmd_err;
    assign s_status[1]   = tip;
    assign s_status[0]   = irq_flag;

    // Open-drain data is always low. Active-low enables are combined so either
    // active controller may pull the bus low; inactive controllers contribute
    // a released value. The slave is paused while the local master owns the
    // bus, preventing self-address recognition in dual-role mode.
    assign scl_pad_o = s_ufm_mode ? ufm_scl_o :
                       (s_master_en ? master_scl_o : 1'b0);
    assign sda_pad_o = s_ufm_mode ? ufm_sda_o :
                       (s_master_en ? master_sda_o : 1'b0);
    assign scl_padoen_o = s_ufm_mode ? 1'b0 :
                           ((s_master_en ? master_scl_oen : 1'b1) &
                            (s_slave_en ? slave_scl_oen : 1'b1));
    assign sda_padoen_o = s_ufm_mode ? 1'b0 :
                           ((s_master_en ? master_sda_oen : 1'b1) &
                            (s_slave_en ? slave_sda_oen : 1'b1));

    assign PREADY  = 1'b1;
    assign PSLVERR = 1'b0;

endmodule
