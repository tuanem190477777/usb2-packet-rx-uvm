`ifndef USB_RX_SCOREBOARD_SVH
`define USB_RX_SCOREBOARD_SVH

`uvm_analysis_imp_decl(_bus)
`uvm_analysis_imp_decl(_link)

// Compares the results of the DUT with the reference model, in order.
class usb_rx_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(usb_rx_scoreboard)

    uvm_analysis_imp_bus  #(usb_rx_item, usb_rx_scoreboard)     bus_export;
    uvm_analysis_imp_link #(usb_link_result, usb_rx_scoreboard) link_export;

    usb_rx_ref_model model;
    bit              check_babble_ok;     // see "Differences" in the README

    int unsigned packet_count;
    int unsigned good_count;
    int unsigned checked_count;
    int unsigned mismatch_count;

    local usb_link_result expected[$];
    local int unsigned    pid_errors_due;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        bus_export  = new("bus_export", this);
        link_export = new("link_export", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        model = usb_rx_ref_model::type_id::create("model");
    endfunction

    // Packets on the UTMI+ bus
    function void write_bus(usb_rx_item item);
        usb_link_result r;

        case (item.obs)
            OBS_STRAY: pid_errors_due++;
            OBS_PID:   if (!usb_rx_ref_model::pid_good(item.bytes[0])) pid_errors_due++;
            default: begin
                packet_count++;
                r = model.predict(item);
                `uvm_info("PACKET", {item.convert2string(), " -> ", r.convert2string()}, UVM_HIGH)
                if (r.has_event())
                    expected.push_back(r);
            end
        endcase
    endfunction

    // Results of the DUT
    function void write_link(usb_link_result actual);
        usb_link_result r;
        string          text;

        checked_count++;
        `uvm_info("RESULT", actual.convert2string(), UVM_HIGH)

        if (actual.kind == RES_PID_ERROR) begin
            if (pid_errors_due == 0)
                mismatch("PID error reported, but the PID was correct");
            else
                pid_errors_due--;
            return;
        end

        if (expected.size() == 0) begin
            mismatch($sformatf("Unexpected %s", actual.kind.name()));
            return;
        end

        r    = expected.pop_front();
        text = r.difference(actual, check_babble_ok);
        if (text != "")
            mismatch(text);
        else if (r.kind != RES_NONE && !r.crc_error && !r.rx_error && !r.babble)
            good_count++;
    endfunction

    function void mismatch(string text);
        mismatch_count++;
        `uvm_error("SCOREBOARD", text)
    endfunction

    // Report results that are still missing, then start again with empty queues.
    function void check_empty(string name);
        if (expected.size() != 0)
            mismatch($sformatf("%s: missing %s", name, expected[0].convert2string()));
        if (pid_errors_due != 0)
            mismatch($sformatf("%s: %0d PID error(s) missing", name, pid_errors_due));
        reset();
    endfunction

    // Call this while the DUT is in reset.
    function void reset();
        expected.delete();
        pid_errors_due = 0;
        model.reset();
    endfunction

    function void check_phase(uvm_phase phase);
        super.check_phase(phase);
        check_empty("End of test");
        if (checked_count == 0)
            `uvm_error("SCOREBOARD", "Nothing was checked")
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SCOREBOARD", $sformatf("packets=%0d checked=%0d good=%0d mismatches=%0d",
            packet_count, checked_count, good_count, mismatch_count), UVM_NONE)
    endfunction

endclass

`endif
