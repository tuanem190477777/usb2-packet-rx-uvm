`timescale 1ns/1ps

// Attaches the checker to the DUT without a change in the RTL.
bind m_usb2_lnkrx usb_rx_sva #(
    .LANES      (PARA_USB2_UTMI_W / 8),
    .LATENCY    (1 + PARA_USB2_PIPE_RX + PARA_USB2_PIPE_CRC),
    .BUSY_DELAY (PARA_USB2_PIPE_RX)
) u_usb_rx_sva (
    .clk        (i_clk_phy),
    .rst_n      (i_rst_n_core),
    .rx_valid   (i_rx_valid),
    .rx_active  (i_rx_active),
    .tok_vld    (o_tok_vld),
    .spl_vld    (o_spl_vld),
    .hs_vld     (o_hs_vld),
    .dat_sop    (o_dat_sop),
    .dat_n      (o_dat_n),
    .dat_end    (o_dat_end),
    .dat_ok     (o_dat_ok),
    .dat_len    (o_dat_len),
    .err_pid    (o_err_pid),
    .err_crc    (o_err_crc),
    .err_stuf   (o_err_stuf),
    .err_babble (o_err_babble),
    .rx_busy    (o_rx_busy)
);
