`ifndef USB_RX_BASE_TEST_SVH
`define USB_RX_BASE_TEST_SVH

// Builds the environment, runs run_sequences() and reports the result.
class usb_rx_base_test extends uvm_test;

    `uvm_component_utils(usb_rx_base_test)

    usb_rx_env    env;
    usb_rx_config cfg;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // End a hung run with a fatal error; +UVM_TIMEOUT can change it.
        uvm_root::get().set_timeout(50ms, 1);

        cfg = usb_rx_config::type_id::create("cfg");
        if (!uvm_config_db #(virtual usb_rx_if)::get(this, "", "vif", cfg.vif))
            `uvm_fatal("NOVIF", "usb_rx_if was not found")

        uvm_config_db #(usb_rx_config)::set(this, "env.agent", "cfg", cfg);
        env = usb_rx_env::type_id::create("env", this);
    endfunction

    // Each test overrides this task.
    virtual task run_sequences();
        `uvm_fatal("TEST", "Select a test with +UVM_TESTNAME")
    endtask

    task run_seq(usb_rx_base_seq seq);
        seq.start(env.agent.sequencer);
    endtask

    task wait_clocks(int count);
        repeat (count)
            @(posedge cfg.vif.clk);
    endtask

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        wait (cfg.vif.rst_n === 1'b1);
        run_sequences();
        wait_clocks(10);
        phase.drop_objection(this);
    endtask

    function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        if (env.agent.driver.sent_count == 0)
            `uvm_error("TEST", "No packet was sent")
    endfunction

    function void report_phase(uvm_phase phase);
        uvm_report_server server;

        super.report_phase(phase);
        server = uvm_report_server::get_server();
        if (server.get_severity_count(UVM_ERROR) == 0 &&
            server.get_severity_count(UVM_FATAL) == 0)
            `uvm_info("FINAL_RESULT", "TEST PASSED", UVM_NONE)
        else
            `uvm_info("FINAL_RESULT", "TEST FAILED", UVM_NONE)
    endfunction

endclass

`endif
