`ifndef USB_RX_SEQUENCER_SVH
`define USB_RX_SEQUENCER_SVH

class usb_rx_sequencer extends uvm_sequencer #(usb_rx_item);

    `uvm_component_utils(usb_rx_sequencer)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

endclass

`endif
