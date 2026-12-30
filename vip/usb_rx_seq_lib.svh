`ifndef USB_RX_SEQ_LIB_SVH
`define USB_RX_SEQ_LIB_SVH

class usb_rx_base_seq extends uvm_sequence #(usb_rx_item);

    `uvm_object_utils(usb_rx_base_seq)

    function new(string name = "usb_rx_base_seq");
        super.new(name);
    endfunction

    // Send one random packet of a kind.
    task send_kind(usb_kind_e k, usb_fault_e f = FAULT_NONE);
        usb_rx_item item = usb_rx_item::type_id::create("item");

        start_item(item);
        if (!item.randomize() with {kind == k; fault == f;})
            `uvm_fatal("SEQ", "Randomization failed")
        finish_item(item);
    endtask

    // Send exactly these bytes.
    task send_bytes(byte_queue_t raw, int error_at = -1);
        usb_rx_item item = usb_rx_item::type_id::create("item");

        start_item(item);
        if (!item.randomize() with {kind == KIND_HANDSHAKE; fault == FAULT_NONE;})
            `uvm_fatal("SEQ", "Randomization failed")
        item.bytes     = raw;
        item.err_index = error_at;
        finish_item(item);
    endtask

    task send_data(bit [3:0] p, int unsigned n, usb_fault_e f = FAULT_NONE);
        usb_rx_item item = usb_rx_item::type_id::create("item");

        start_item(item);
        item.c_size.constraint_mode(0);
        if (!item.randomize() with {
                kind == KIND_DATA; pid == p; size == n; fault == f; gap_percent <= 30;})
            `uvm_fatal("SEQ", "Randomization failed")
        finish_item(item);
    endtask

    task send_token(bit [3:0] p, bit [10:0] f);
        usb_rx_item item = usb_rx_item::type_id::create("item");

        start_item(item);
        if (!item.randomize() with {
                kind == KIND_TOKEN; pid == p; field == f; fault == FAULT_NONE;
                gap_percent == 0; ipg <= 5;})
            `uvm_fatal("SEQ", "Randomization failed")
        finish_item(item);
    endtask

endclass

// Packets with known CRC values, written as raw bytes. They check the DUT and
// the reference model without using the CRC functions of the testbench.
class usb_rx_known_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_known_seq)

    localparam int PACKETS = 7;

    function new(string name = "usb_rx_known_seq");
        super.new(name);
    endfunction

    virtual task body();
        send_bytes('{8'h2D, 8'h00, 8'h10});                      // SETUP, address 0, endpoint 0
        send_bytes('{8'hC3, 8'h80, 8'h06, 8'h00, 8'h01, 8'h00,
                     8'h00, 8'h40, 8'h00, 8'hDD, 8'h94});        // DATA0, GET_DESCRIPTOR
        send_bytes('{8'hD2});                                    // ACK
        send_bytes('{8'hA5, 8'h01, 8'hE8});                      // SOF, frame 1
        send_bytes('{8'h2D, 8'h15, 8'hEF});                      // SETUP, address 15h, endpoint Eh
        send_bytes('{8'hC3, 8'h00, 8'h01, 8'h02, 8'h03, 8'hEF, 8'h7A});
        send_bytes('{8'h4B, 8'h00, 8'h00});                      // DATA1 without payload
    endtask

endclass

// Tokens, split tokens, handshakes and the EXT + LPM pair.
class usb_rx_token_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_token_seq)

    function new(string name = "usb_rx_token_seq");
        super.new(name);
    endfunction

    virtual task body();
        bit [3:0] pids[4] = '{PID_OUT, PID_IN, PID_SETUP, PID_PING};

        for (int frame = 0; frame < 2048; frame++)
            send_token(PID_SOF, frame);

        foreach (pids[i])
            repeat (40)
                send_token(pids[i], $urandom());

        repeat (40) begin
            send_kind(KIND_SPLIT);
            send_kind(KIND_HANDSHAKE);
            send_kind(KIND_EXT);
            send_kind(KIND_SUB);
        end
    endtask

endclass

// Data packets around every size limit, including babble.
class usb_rx_data_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_data_seq)

    function new(string name = "usb_rx_data_seq");
        super.new(name);
    endfunction

    virtual task body();
        int unsigned sizes[] = '{0, 1, 2, 3, 7, 8, 9, 63, 64, 65, 511, 512, 513, 1023, 1024};
        bit [3:0]    pids[4] = '{PID_DATA0, PID_DATA1, PID_DATA2, PID_MDATA};

        foreach (sizes[i])
            foreach (pids[j])
                send_data(pids[j], sizes[i]);

        send_data(PID_DATA0, 1025);
        send_data(PID_DATA1, 1026);
        send_data(PID_DATA2, 1040);
        send_data(PID_DATA0, 8);        // recovery after babble
    endtask

endclass

// One data packet without gaps, used by the reset test.
class usb_rx_one_data_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_one_data_seq)

    function new(string name = "usb_rx_one_data_seq");
        super.new(name);
    endfunction

    virtual task body();
        send_data(PID_DATA0, 64);
    endtask

endclass

// Every fault on every packet kind, and a good packet after each one.
class usb_rx_error_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_error_seq)

    function new(string name = "usb_rx_error_seq");
        super.new(name);
    endfunction

    virtual task body();
        usb_kind_e   kinds[4] = '{KIND_TOKEN, KIND_SPLIT, KIND_HANDSHAKE, KIND_DATA};
        byte_queue_t raw;

        foreach (kinds[i])
            for (int f = FAULT_PID; f <= FAULT_LONG; f++) begin
                if (kinds[i] == KIND_HANDSHAKE && f inside {FAULT_CRC, FAULT_SHORT})
                    continue;
                repeat (12) begin
                    send_kind(kinds[i], usb_fault_e'(f));
                    send_kind(KIND_TOKEN);
                end
            end

        // Extended token with an error; the EXT token itself is good.
        for (int f = FAULT_PID; f <= FAULT_LONG; f++)
            repeat (6) begin
                send_kind(KIND_EXT);
                send_kind(KIND_SUB, usb_fault_e'(f));
                send_kind(KIND_TOKEN);
            end
        repeat (6)
            send_kind(KIND_EXT, FAULT_PID);

        // Each wrong bit of a token must be found.
        for (int b = 0; b < 24; b++) begin
            raw = '{8'h2D, 8'h15, 8'hEF};
            raw[b / 8] ^= (8'h01 << (b % 8));
            send_bytes(raw);
        end

        // Data packets that are too short to hold a CRC.
        send_bytes('{8'hC3});
        for (int value = 0; value < 256; value++) begin
            raw = '{8'hC3, 8'h00};
            raw[1] = value;
            send_bytes(raw);
        end
    endtask

endclass

// Mixed traffic. About one packet in four has a fault.
class usb_rx_random_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_random_seq)

    int unsigned num_items = 600;

    function new(string name = "usb_rx_random_seq");
        super.new(name);
    endfunction

    virtual task body();
        usb_rx_item item;
        bit         after_ext;

        void'($value$plusargs("NUM_ITEMS=%d", num_items));

        repeat (num_items) begin
            item = usb_rx_item::type_id::create("item");
            start_item(item);
            if (!item.randomize() with {
                    if (after_ext) kind == KIND_SUB;
                    else           kind != KIND_SUB;
                    fault dist {FAULT_NONE := 15, FAULT_PID := 1, FAULT_CRC := 1,
                                FAULT_RXERR := 1, FAULT_SHORT := 1, FAULT_LONG := 1};
                    // EXT with other faults is in usb_rx_issue_seq.
                    (kind == KIND_EXT) -> fault inside {FAULT_NONE, FAULT_PID};})
                `uvm_fatal("SEQ", "Randomization failed")
            finish_item(item);
            after_ext = (item.kind == KIND_EXT && item.fault == FAULT_NONE);
        end
    endtask

endclass

// Cases where the current RTL differs from the specification (see README).
class usb_rx_issue_seq extends usb_rx_base_seq;

    `uvm_object_utils(usb_rx_issue_seq)

    localparam int CASES = 3;
    int number = 1;

    function new(string name = "usb_rx_issue_seq");
        super.new(name);
    endfunction

    virtual task body();
        case (number)
            // EXT token with a wrong CRC5: crc_err is expected.
            1: send_kind(KIND_EXT, FAULT_CRC);
            // EXT token with RXError: it must be dropped, so the next token is a normal one.
            2: begin
                send_kind(KIND_EXT, FAULT_RXERR);
                send_kind(KIND_TOKEN);
            end
            // Babble with a correct CRC16: the packet must not be reported as good.
            default: send_data(PID_DATA0, 1025);
        endcase
    endtask

endclass

`endif
