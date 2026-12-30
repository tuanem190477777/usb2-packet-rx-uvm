`timescale 1ns/1ps

// Checks on the pins of the packet receiver. Attached with bind (usb_rx_bind.sv).
module usb_rx_sva #(
    parameter int LANES   = 1,
    parameter int LATENCY = 1,       // clocks from the end of a packet to its result
    parameter int BUSY_DELAY = 0     // clocks from RXActive to rx_busy
) (
    input logic        clk,
    input logic        rst_n,
    input logic [1:0]  rx_valid,
    input logic        rx_active,
    input logic        tok_vld,
    input logic        spl_vld,
    input logic        hs_vld,
    input logic        dat_sop,
    input logic [1:0]  dat_n,
    input logic        dat_end,
    input logic        dat_ok,
    input logic [11:0] dat_len,
    input logic        err_pid,
    input logic        err_crc,
    input logic        err_stuf,
    input logic        err_babble,
    input logic        rx_busy
);

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    default clocking cb @(posedge clk); endclocking

    // A data packet is open between dat_sop and dat_end.
    logic open;
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n)       open <= 1'b0;
        else if (dat_sop) open <= 1'b1;
        else if (dat_end) open <= 1'b0;

    sequence end_of_packet;
        rx_active ##1 !rx_active;
    endsequence

    a_known: assert property (disable iff (!rst_n)
        !$isunknown({tok_vld, spl_vld, hs_vld, dat_sop, dat_n, dat_end,
                     err_pid, err_crc, err_stuf, err_babble, rx_busy}))
        else `uvm_error("SVA", "Unknown value on a control output")

    a_reset: assert property (
        !rst_n |-> {tok_vld, spl_vld, hs_vld, dat_sop, dat_n, dat_end,
                    err_pid, err_crc, err_stuf, err_babble} == '0)
        else `uvm_error("SVA", "An output is active in reset")

    a_one_result: assert property (disable iff (!rst_n)
        $onehot0({tok_vld, spl_vld, hs_vld, dat_end}))
        else `uvm_error("SVA", "More than one packet result in one clock")

    a_good_no_error: assert property (disable iff (!rst_n)
        (tok_vld || spl_vld || hs_vld) |-> !(err_crc || err_stuf || err_babble))
        else `uvm_error("SVA", "A packet is reported as valid and as an error")

    a_ok_no_error: assert property (disable iff (!rst_n)
        (dat_end && dat_ok) |-> !(err_crc || err_stuf))
        else `uvm_error("SVA", "dat_ok together with a CRC or receive error")

    a_babble: assert property (disable iff (!rst_n)
        err_babble |-> dat_end && dat_len > 1024)
        else `uvm_error("SVA", "Babble without a long data packet")

    a_lanes: assert property (disable iff (!rst_n)
        dat_n <= LANES)
        else `uvm_error("SVA", "More payload bytes than lanes")

    a_payload_open: assert property (disable iff (!rst_n)
        (dat_n != 0 || dat_end) |-> open)
        else `uvm_error("SVA", "Payload or dat_end without dat_sop")

    a_data_end: assert property (disable iff (!rst_n)
        end_of_packet |-> ##LATENCY (dat_end == open))
        else `uvm_error("SVA", "dat_end is missing or late")

    a_result_time: assert property (disable iff (!rst_n)
        (tok_vld || spl_vld || hs_vld || err_crc || err_stuf || err_babble) |->
        $past(!rx_active, LATENCY) && $past(rx_active, LATENCY + 1))
        else `uvm_error("SVA", "Result without the end of a packet")

    a_stray: assert property (disable iff (!rst_n)
        (rx_valid[0] && !rx_active) |-> ##LATENCY err_pid)
        else `uvm_error("SVA", "Byte without RXActive was not reported")

    a_busy: assert property (disable iff (!rst_n)
        rx_active [*BUSY_DELAY + 1] |-> rx_busy)
        else `uvm_error("SVA", "rx_busy is low during a packet")

    c_token:     cover property (disable iff (!rst_n) end_of_packet ##LATENCY tok_vld);
    c_split:     cover property (disable iff (!rst_n) end_of_packet ##LATENCY spl_vld);
    c_handshake: cover property (disable iff (!rst_n) end_of_packet ##LATENCY hs_vld);
    c_data_ok:   cover property (disable iff (!rst_n) dat_end && dat_ok);
    c_babble:    cover property (disable iff (!rst_n) err_babble);
    c_stray:     cover property (disable iff (!rst_n) rx_valid[0] && !rx_active);

endmodule
