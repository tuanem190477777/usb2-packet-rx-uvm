`timescale 1ns/1ps

// +define+USB_RX_16BIT selects the 16-bit interface, +define+USB_RX_PIPE the
// optional pipeline stages of the DUT.
`ifdef USB_RX_PIPE
`define USB_RX_PIPE_VALUE 1
`else
`define USB_RX_PIPE_VALUE 0
`endif

module tb_top;

    import uvm_pkg::*;
    import usb_rx_vip_pkg::*;
    import usb_rx_test_pkg::*;

    logic clk = 1'b0;
    always #8.333 clk = ~clk;       // 60 MHz UTMI+ clock

    usb_rx_if   rx_if   (.clk(clk));
    usb_link_if link_if (.clk(clk));

    assign link_if.rst_n = rx_if.rst_n;

    m_usb2_lnkrx #(
        .PARA_USB2_PIPE_RX  (`USB_RX_PIPE_VALUE),
        .PARA_USB2_PIPE_CRC (`USB_RX_PIPE_VALUE),
        .PARA_USB2_UTMI_W   (8 * LANES)
    ) dut (
        .i_clk_phy    (clk),
        .i_rst_n_core (rx_if.rst_n),
        .i_rx_data    (rx_if.data),
        .i_rx_valid   (rx_if.valid),
        .i_rx_active  (rx_if.active),
        .i_rx_err     (rx_if.err),
        .o_tok_vld    (link_if.tok_vld),
        .o_tok_ext    (link_if.tok_ext),
        .o_tok_efld   (link_if.tok_efld),
        .o_tok_pid    (link_if.tok_pid),
        .o_tok_fld    (link_if.tok_fld),
        .o_spl_vld    (link_if.spl_vld),
        .o_hs_vld     (link_if.hs_vld),
        .o_hs_pid     (link_if.hs_pid),
        .o_dat_sop    (link_if.dat_sop),
        .o_dat_pid    (link_if.dat_pid),
        .o_dat_n      (link_if.dat_n),
        .o_dat_b      (link_if.dat_b),
        .o_dat_end    (link_if.dat_end),
        .o_dat_ok     (link_if.dat_ok),
        .o_dat_len    (link_if.dat_len),
        .o_err_pid    (link_if.err_pid),
        .o_err_crc    (link_if.err_crc),
        .o_err_stuf   (link_if.err_stuf),
        .o_err_babble (link_if.err_babble),
        .o_rx_busy    (link_if.rx_busy)
    );

    initial begin
        rx_if.rst_n = 1'b0;
        repeat (5)
            @(posedge clk);
        @(negedge clk);
        rx_if.rst_n = 1'b1;
    end

    initial
        if ($test$plusargs("DUMP")) begin
            $dumpfile("dump.vcd");
            $dumpvars(0, tb_top);
        end

    initial begin
        uvm_config_db #(virtual usb_rx_if)::set(null, "*", "vif", rx_if);
        uvm_config_db #(virtual usb_link_if)::set(null, "*", "link_vif", link_if);
        run_test("usb_rx_full_test");
    end

endmodule
