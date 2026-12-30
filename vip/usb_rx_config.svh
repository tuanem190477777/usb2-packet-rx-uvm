`ifndef USB_RX_CONFIG_SVH
`define USB_RX_CONFIG_SVH

class usb_rx_config extends uvm_object;

    `uvm_object_utils(usb_rx_config)

    virtual usb_rx_if       vif;
    uvm_active_passive_enum is_active = UVM_ACTIVE;

    function new(string name = "usb_rx_config");
        super.new(name);
    endfunction

endclass

`endif
