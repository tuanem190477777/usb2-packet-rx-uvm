`ifndef USB_RX_ENV_SVH
`define USB_RX_ENV_SVH

class usb_rx_env extends uvm_env;

    `uvm_component_utils(usb_rx_env)

    usb_rx_agent      agent;
    usb_link_monitor  link_monitor;
    usb_rx_scoreboard scoreboard;
    usb_rx_coverage   coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agent        = usb_rx_agent::type_id::create("agent", this);
        link_monitor = usb_link_monitor::type_id::create("link_monitor", this);
        scoreboard   = usb_rx_scoreboard::type_id::create("scoreboard", this);
        coverage     = usb_rx_coverage::type_id::create("coverage", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agent.monitor.ap.connect(scoreboard.bus_export);
        agent.monitor.ap.connect(coverage.analysis_export);
        link_monitor.ap.connect(scoreboard.link_export);
    endfunction

    // Forget everything that was in progress. Call this while the DUT is in reset.
    function void reset();
        scoreboard.reset();
        coverage.reset();
    endfunction

endclass

`endif
