`ifndef USB_RX_TESTS_SVH
`define USB_RX_TESTS_SVH

// Seven packets with known CRC values.
class usb_rx_smoke_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_smoke_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_known_seq known_seq = usb_rx_known_seq::type_id::create("known_seq");

        run_seq(known_seq);
        wait_clocks(5);
        if (env.scoreboard.good_count != usb_rx_known_seq::PACKETS)
            `uvm_error("TEST", $sformatf("%0d of %0d known packets were accepted",
                env.scoreboard.good_count, usb_rx_known_seq::PACKETS))
    endtask

endclass

// All frame numbers, tokens, split tokens, handshakes and LPM.
class usb_rx_token_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_token_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_token_seq token_seq = usb_rx_token_seq::type_id::create("token_seq");

        run_seq(token_seq);
    endtask

endclass

// Data packets from 0 to 1024 bytes, and babble.
class usb_rx_data_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_data_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_data_seq data_seq = usb_rx_data_seq::type_id::create("data_seq");

        run_seq(data_seq);
    endtask

endclass

// Every fault on every packet kind.
class usb_rx_error_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_error_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_error_seq error_seq = usb_rx_error_seq::type_id::create("error_seq");

        run_seq(error_seq);
    endtask

endclass

// Mixed traffic; +NUM_ITEMS sets the length.
class usb_rx_random_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_random_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_random_seq random_seq = usb_rx_random_seq::type_id::create("random_seq");

        run_seq(random_seq);
    endtask

endclass

// Reset in the middle of a packet.
class usb_rx_reset_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_reset_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_known_seq known_seq;

        // Reset at several points of a packet, then check that traffic works again.
        for (int i = 0; i < 8; i++) begin
            usb_rx_one_data_seq packet_seq = usb_rx_one_data_seq::type_id::create("packet_seq");

            fork
                run_seq(packet_seq);
            join_none
            wait (cfg.vif.active === 1'b1);
            wait_clocks(1 + 3 * i);
            env.scoreboard.check_empty("Before reset");
            #2ns cfg.vif.rst_n = 1'b0;
            wait fork;

            env.reset();
            wait_clocks(3);
            #2ns cfg.vif.rst_n = 1'b1;
            wait_clocks(2);

            known_seq = usb_rx_known_seq::type_id::create("known_seq");
            run_seq(known_seq);
        end

        wait_clocks(5);
        if (env.scoreboard.good_count != 8 * usb_rx_known_seq::PACKETS)
            `uvm_error("TEST", $sformatf("%0d good packets, expected %0d",
                env.scoreboard.good_count, 8 * usb_rx_known_seq::PACKETS))
    endtask

endclass

// All sequences in one run (default).
class usb_rx_full_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_full_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_known_seq known_seq = usb_rx_known_seq::type_id::create("known_seq");
        usb_rx_token_seq token_seq = usb_rx_token_seq::type_id::create("token_seq");
        usb_rx_data_seq data_seq = usb_rx_data_seq::type_id::create("data_seq");
        usb_rx_error_seq error_seq = usb_rx_error_seq::type_id::create("error_seq");
        usb_rx_random_seq random_seq = usb_rx_random_seq::type_id::create("random_seq");

        run_seq(known_seq);
        run_seq(token_seq);
        run_seq(data_seq);
        run_seq(error_seq);
        run_seq(random_seq);
    endtask

endclass

// Shows the differences between the RTL and the specification. It fails on the
// current RTL on purpose; see the README.
class usb_rx_issue_test extends usb_rx_base_test;

    `uvm_component_utils(usb_rx_issue_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_sequences();
        usb_rx_issue_seq issue_seq;

        env.scoreboard.check_babble_ok = 1;
        for (int i = 1; i <= usb_rx_issue_seq::CASES; i++) begin
            issue_seq        = usb_rx_issue_seq::type_id::create("issue_seq");
            issue_seq.number = i;
            run_seq(issue_seq);
            wait_clocks(10);
            env.scoreboard.check_empty($sformatf("Case %0d", i));
        end
    endtask

endclass

`endif
