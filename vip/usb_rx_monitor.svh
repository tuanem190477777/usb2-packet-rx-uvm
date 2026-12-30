`ifndef USB_RX_MONITOR_SVH
`define USB_RX_MONITOR_SVH

// Watches the UTMI+ pins only. Reports each PID byte, each stray byte and each
// complete packet.
class usb_rx_monitor extends uvm_monitor;

    `uvm_component_utils(usb_rx_monitor)

    virtual usb_rx_if                 vif;
    uvm_analysis_port #(usb_rx_item) ap;
    int unsigned                      packet_count;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        usb_rx_item  packet;
        int unsigned idle_count;

        forever begin
            @(vif.mon_cb);

            if (vif.mon_cb.rst_n !== 1'b1) begin
                packet     = null;
                idle_count = 0;
                continue;
            end

            if (vif.mon_cb.active) begin
                if (packet == null) begin
                    packet             = usb_rx_item::type_id::create("packet");
                    packet.idle_before = idle_count;
                    idle_count         = 0;
                end
                collect(packet);
            end
            else begin
                idle_count++;
                if (packet != null)
                    finish(packet);
                packet = null;
                if (vif.mon_cb.valid[0])
                    publish(OBS_STRAY, null);
            end
        end
    endtask

    function void collect(usb_rx_item packet);
        bit first = (packet.bytes.size() == 0);

        if (!vif.mon_cb.valid[0]) begin
            if (!first)
                packet.had_gap = 1;
            return;
        end

        packet.bytes.push_back(vif.mon_cb.data[7:0]);
        if (LANES == 2 && vif.mon_cb.valid[1])
            packet.bytes.push_back(vif.mon_cb.data[15:8]);
        if (vif.mon_cb.err)
            packet.rx_error = 1;
        if (first)
            publish(OBS_PID, packet);
    endfunction

    function void finish(usb_rx_item packet);
        if (packet.bytes.size() == 0)
            return;
        packet_count++;
        publish(OBS_PACKET, packet);
    endfunction

    function void publish(usb_obs_e obs, usb_rx_item source);
        usb_rx_item item = usb_rx_item::type_id::create("item");

        if (source != null)
            item.copy(source);
        item.obs = obs;
        ap.write(item);
    endfunction

endclass

`endif
