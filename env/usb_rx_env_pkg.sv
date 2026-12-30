`timescale 1ns/1ps

package usb_rx_env_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import usb_rx_vip_pkg::*;

    `include "usb_link_result.svh"
    `include "usb_link_monitor.svh"
    `include "usb_rx_ref_model.svh"
    `include "usb_rx_scoreboard.svh"
    `include "usb_rx_coverage.svh"
    `include "usb_rx_env.svh"

endpackage
