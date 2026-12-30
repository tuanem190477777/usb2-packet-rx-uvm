`ifndef USB_RX_DRIVER_SVH
`define USB_RX_DRIVER_SVH

// Plays the role of the PHY: sends the bytes of each packet on the UTMI+ lanes.
class usb_rx_driver extends uvm_driver #(usb_rx_item);

    `uvm_component_utils(usb_rx_driver)

    virtual usb_rx_if vif;
    int unsigned      sent_count;
    local realtime    last_clock = -1;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
        idle_bus();
        wait (vif.rst_n === 1'b1);
        next_clock();

        forever begin
            seq_item_port.get_next_item(req);
            // A sequence can start between two clocks, or at a clock edge before the
            // clocking block. Without this wait the first byte could be overwritten.
            if ($realtime != last_clock)
                next_clock();
            send(req);
            sent_count++;
            seq_item_port.item_done();
        end
    endtask

    task next_clock();
        @(vif.drv_cb);
        last_clock = $realtime;
    endtask

    task idle_bus();
        vif.drv_cb.active <= 1'b0;
        vif.drv_cb.valid  <= 2'b00;
        vif.drv_cb.data   <= 16'h0000;
        vif.drv_cb.err    <= 1'b0;
    endtask

    // Drive one beat of up to LANES bytes, starting at bytes[index].
    task drive_beat(usb_rx_item item, int index);
        logic [15:0] data  = $urandom();
        logic [1:0]  valid = 2'b01;
        logic        err   = (item.err_index == index);

        data[7:0] = item.bytes[index];
        if (LANES == 2 && index + 1 < item.bytes.size()) begin
            data[15:8] = item.bytes[index + 1];
            valid      = 2'b11;
            err       |= (item.err_index == index + 1);
        end

        vif.drv_cb.data  <= data;
        vif.drv_cb.valid <= valid;
        vif.drv_cb.err   <= err;
        next_clock();
        vif.drv_cb.valid <= 2'b00;
        vif.drv_cb.err   <= 1'b0;
    endtask

    task send(usb_rx_item item);
        vif.drv_cb.active <= 1'b1;
        repeat (item.lead)
            next_clock();

        for (int i = 0; i < item.bytes.size(); i += LANES) begin
            while (i > 0 && $urandom_range(99) < item.gap_percent)
                next_clock();
            drive_beat(item, i);
        end

        repeat (item.tail)
            next_clock();

        vif.drv_cb.active <= 1'b0;
        for (int i = 0; i < item.ipg; i++) begin
            vif.drv_cb.valid <= (i < item.stray) ? 2'b01 : 2'b00;
            vif.drv_cb.data  <= $urandom();
            next_clock();
        end
        idle_bus();
    endtask

endclass

`endif
