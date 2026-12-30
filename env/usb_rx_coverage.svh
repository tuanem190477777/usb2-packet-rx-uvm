`ifndef USB_RX_COVERAGE_SVH
`define USB_RX_COVERAGE_SVH

class usb_rx_coverage extends uvm_subscriber #(usb_rx_item);

    `uvm_component_utils(usb_rx_coverage)

    typedef enum {GOOD, BAD_PID, BAD_CRC, RX_ERROR, BABBLE} outcome_e;

    local usb_rx_ref_model model;
    local bit              extended;

    covergroup packet_cg with function sample(
        bit [3:0] pid, usb_kind_e format, outcome_e outcome,
        int payload, int idle, bit gap);

        option.per_instance = 1;

        cp_pid: coverpoint pid iff (outcome == GOOD) {
            bins pid[] = {[0:15]};
        }
        cp_format:  coverpoint format;
        cp_outcome: coverpoint outcome;

        cp_size: coverpoint payload iff (format == KIND_DATA && outcome == GOOD) {
            bins zero    = {0};
            bins one     = {1};
            bins small_  = {[2:63]};
            bins max_fs  = {64};
            bins medium_ = {[65:511]};
            bins max_hs  = {512};
            bins large_  = {[513:1023]};
            bins max_iso = {1024};
        }
        cp_idle: coverpoint idle {
            bins back_to_back = {1};
            bins short_gap    = {[2:5]};
            bins long_gap     = {[6:$]};
        }
        cp_gap: coverpoint gap;

        format_x_outcome: cross cp_format, cp_outcome {
            // Only a data packet can be too long.
            ignore_bins babble = binsof(cp_outcome) intersect {BABBLE} &&
                                 !binsof(cp_format) intersect {KIND_DATA};
            // Tested by usb_rx_issue_test.
            ignore_bins issue  = binsof(cp_format) intersect {KIND_EXT} &&
                                 binsof(cp_outcome) intersect {BAD_CRC, RX_ERROR};
        }
    endgroup

    covergroup stray_cg;
        option.per_instance = 1;
        cp_stray: coverpoint 1'b1 {
            bins stray_byte = {1'b1};
        }
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        packet_cg = new();
        stray_cg  = new();
        model     = usb_rx_ref_model::type_id::create("cov_model");
    endfunction

    function void write(usb_rx_item t);
        usb_link_result r;
        outcome_e       outcome;
        usb_kind_e      format;

        if (t.obs == OBS_STRAY)
            stray_cg.sample();
        if (t.obs != OBS_PACKET)
            return;

        r      = model.predict(t);
        format = usb_rx_ref_model::format_of(t, extended);

        if (!usb_rx_ref_model::pid_good(t.bytes[0])) outcome = BAD_PID;
        else if (r.rx_error)                         outcome = RX_ERROR;
        else if (r.babble)                           outcome = BABBLE;
        else if (r.crc_error)                        outcome = BAD_CRC;
        else                                         outcome = GOOD;

        packet_cg.sample(t.bytes[0][3:0], format, outcome, r.length, t.idle_before, t.had_gap);
        extended = (format == KIND_EXT && outcome == GOOD);
    endfunction

    function void reset();
        extended = 0;
        model.reset();
    endfunction

    function real percent();
        return (packet_cg.get_inst_coverage() + stray_cg.get_inst_coverage()) / 2.0;
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COVERAGE", $sformatf("packets=%0.2f%% (pid=%0.0f size=%0.0f idle=%0.0f cross=%0.0f) stray=%0.0f%%",
            packet_cg.get_inst_coverage(), packet_cg.cp_pid.get_inst_coverage(),
            packet_cg.cp_size.get_inst_coverage(), packet_cg.cp_idle.get_inst_coverage(),
            packet_cg.format_x_outcome.get_inst_coverage(), stray_cg.get_inst_coverage()), UVM_NONE)
    endfunction

endclass

`endif
