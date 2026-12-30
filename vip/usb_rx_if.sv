`timescale 1ns/1ps

// UTMI+ receive side: the byte stream that the PHY sends to the link.
interface usb_rx_if (input logic clk);

    logic        rst_n;
    logic [15:0] data;
    logic [1:0]  valid;
    logic        active;
    logic        err;

    clocking drv_cb @(posedge clk);
        default input #1step output #1ns;
        output data, valid, active, err;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1step;
        input rst_n, data, valid, active, err;
    endclocking

endinterface
