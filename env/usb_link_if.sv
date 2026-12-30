`timescale 1ns/1ps

// Outputs of the packet receiver towards the protocol engines.
interface usb_link_if (input logic clk);

    logic        rst_n;
    logic        tok_vld, tok_ext;
    logic [10:0] tok_efld, tok_fld;
    logic [3:0]  tok_pid;
    logic        spl_vld;
    logic        hs_vld;
    logic [3:0]  hs_pid;
    logic        dat_sop;
    logic [3:0]  dat_pid;
    logic [1:0]  dat_n;
    logic [15:0] dat_b;
    logic        dat_end, dat_ok;
    logic [11:0] dat_len;
    logic        err_pid, err_crc, err_stuf, err_babble;
    logic        rx_busy;

    clocking mon_cb @(posedge clk);
        default input #1step;
        input rst_n, tok_vld, tok_ext, tok_efld, tok_fld, tok_pid, spl_vld, hs_vld, hs_pid,
              dat_sop, dat_pid, dat_n, dat_b, dat_end, dat_ok, dat_len,
              err_pid, err_crc, err_stuf, err_babble, rx_busy;
    endclocking

endinterface
