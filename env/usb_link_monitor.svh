`ifndef USB_LINK_MONITOR_SVH
`define USB_LINK_MONITOR_SVH

// Collects the outputs of the receiver into one result per packet.
class usb_link_monitor extends uvm_monitor;

    `uvm_component_utils(usb_link_monitor)

    virtual usb_link_if                   vif;
    uvm_analysis_port #(usb_link_result) ap;

    local byte_queue_t payload;
    local bit [3:0]    data_pid;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual usb_link_if)::get(this, "", "link_vif", vif))
            `uvm_fatal("NOVIF", "usb_link_if was not found")
    endfunction

    virtual task run_phase(uvm_phase phase);
        forever begin
            @(vif.mon_cb);
            if (vif.mon_cb.rst_n !== 1'b1)
                payload.delete();
            else
                sample();
        end
    endtask

    function void sample();
        usb_link_result result;

        if (vif.mon_cb.err_pid) begin
            result      = usb_link_result::type_id::create("result");
            result.kind = RES_PID_ERROR;
            ap.write(result);
        end

        if (vif.mon_cb.dat_sop) begin
            payload.delete();
            data_pid = vif.mon_cb.dat_pid;
        end
        if (vif.mon_cb.dat_n >= 1)
            payload.push_back(vif.mon_cb.dat_b[7:0]);
        if (vif.mon_cb.dat_n == 2)
            payload.push_back(vif.mon_cb.dat_b[15:8]);

        result           = usb_link_result::type_id::create("result");
        result.crc_error = vif.mon_cb.err_crc;
        result.rx_error  = vif.mon_cb.err_stuf;
        result.babble    = vif.mon_cb.err_babble;

        if (vif.mon_cb.tok_vld) begin
            result.kind      = RES_TOKEN;
            result.pid       = vif.mon_cb.tok_pid;
            result.field     = vif.mon_cb.tok_fld;
            result.ext       = vif.mon_cb.tok_ext;
            result.ext_field = vif.mon_cb.tok_efld;
        end
        else if (vif.mon_cb.spl_vld) begin
            result.kind  = RES_SPLIT;
            result.field = vif.mon_cb.tok_fld;
        end
        else if (vif.mon_cb.hs_vld) begin
            result.kind = RES_HANDSHAKE;
            result.pid  = vif.mon_cb.hs_pid;
        end
        else if (vif.mon_cb.dat_end) begin
            result.kind    = RES_DATA;
            result.pid     = data_pid;
            result.length  = vif.mon_cb.dat_len;
            result.data_ok = vif.mon_cb.dat_ok;
            result.payload = payload;
            payload.delete();
        end

        if (result.has_event())
            ap.write(result);
    endfunction

endclass

`endif
