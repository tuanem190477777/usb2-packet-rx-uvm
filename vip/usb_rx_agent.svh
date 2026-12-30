`ifndef USB_RX_AGENT_SVH
`define USB_RX_AGENT_SVH

class usb_rx_agent extends uvm_agent;

    `uvm_component_utils(usb_rx_agent)

    usb_rx_config    cfg;
    usb_rx_sequencer sequencer;
    usb_rx_driver    driver;
    usb_rx_monitor   monitor;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db #(usb_rx_config)::get(this, "", "cfg", cfg))
            `uvm_fatal("NOCFG", "usb_rx_config was not found")

        monitor = usb_rx_monitor::type_id::create("monitor", this);
        if (cfg.is_active == UVM_ACTIVE) begin
            sequencer = usb_rx_sequencer::type_id::create("sequencer", this);
            driver    = usb_rx_driver::type_id::create("driver", this);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        monitor.vif = cfg.vif;
        if (cfg.is_active == UVM_ACTIVE) begin
            driver.vif = cfg.vif;
            driver.seq_item_port.connect(sequencer.seq_item_export);
        end
    endfunction

endclass

`endif
