`ifndef USB_RX_ITEM_SVH
`define USB_RX_ITEM_SVH

// One USB packet. The driver sends bytes[]; the monitor fills it from the bus.
class usb_rx_item extends uvm_sequence_item;

    // Stimulus
    rand usb_kind_e   kind;
    rand bit [3:0]    pid;
    rand bit [18:0]   field;          // address/endpoint, frame number or split fields
    rand int unsigned size;           // payload bytes of a data packet
    rand usb_fault_e  fault;
    rand int unsigned lead;           // RXActive high before the PID
    rand int unsigned tail;           // RXActive high after the last byte
    rand int unsigned ipg;            // idle clocks after the packet
    rand int unsigned gap_percent;    // chance of a clock without RXValid
    rand int unsigned stray;          // bytes with RXValid but no RXActive, in the idle time

    // Packet on the bus
    byte_queue_t bytes;
    int          err_index = -1;      // byte sent with RXError, -1 for none

    // Filled by the monitor
    usb_obs_e    obs;
    bit          rx_error;
    int unsigned idle_before;
    bit          had_gap;

    constraint c_kind {
        soft kind dist {KIND_TOKEN := 4, KIND_SPLIT := 1, KIND_EXT := 1,
                        KIND_HANDSHAKE := 3, KIND_DATA := 5};
    }

    constraint c_pid {
        (kind == KIND_TOKEN)     -> pid inside {PID_OUT, PID_IN, PID_SETUP, PID_SOF, PID_PING};
        (kind == KIND_SPLIT)     -> pid == PID_SPLIT;
        (kind == KIND_EXT)       -> pid == PID_EXT;
        (kind == KIND_SUB)       -> pid == 4'h3;
        (kind == KIND_HANDSHAKE) -> pid inside {PID_ACK, PID_NAK, PID_STALL, PID_NYET, PID_ERR};
        (kind == KIND_DATA)      -> pid inside {PID_DATA0, PID_DATA1, PID_DATA2, PID_MDATA};
        solve kind before pid;
    }

    constraint c_size {
        size <= MAX_PAYLOAD + 16;
        size dist {0 := 4, 1 := 3, [2:63] :/ 40, 64 := 5, [65:511] :/ 8, 512 := 3,
                   [513:1022] :/ 3, 1023 := 1, 1024 := 2, [1025:1040] :/ 2};
    }

    // A handshake has no CRC and no byte to remove.
    constraint c_fault {
        (kind == KIND_HANDSHAKE) -> !(fault inside {FAULT_CRC, FAULT_SHORT});
    }

    constraint c_timing {
        lead inside {[0:3]};
        tail inside {[0:2]};
        ipg  inside {[1:20]};
        ipg  dist {1 := 3, [2:5] :/ 4, [6:20] :/ 3};
        gap_percent dist {0 := 2, 30 := 1, 80 := 1};
        stray dist {0 := 19, [1:3] :/ 1};
        stray < ipg;
    }

    `uvm_object_utils(usb_rx_item)

    function new(string name = "usb_rx_item");
        super.new(name);
    endfunction

    function void post_randomize();
        build_packet();
        insert_fault();
    endfunction

    // PID, fields or payload, and a correct CRC.
    function void build_packet();
        bit [15:0] crc;

        bytes.delete();
        err_index = -1;
        bytes.push_back({~pid, pid});

        case (kind)
            KIND_TOKEN, KIND_EXT, KIND_SUB: begin
                bytes.push_back(field[7:0]);
                bytes.push_back({usb_crc5({8'h0, field[10:0]}, 11), field[10:8]});
            end
            KIND_SPLIT: begin
                bytes.push_back(field[7:0]);
                bytes.push_back(field[15:8]);
                bytes.push_back({usb_crc5(field, 19), field[18:16]});
            end
            KIND_DATA: begin
                repeat (size)
                    bytes.push_back($urandom_range(255));
                crc = usb_crc16(bytes, size);
                bytes.push_back(crc[7:0]);
                bytes.push_back(crc[15:8]);
            end
            default: ;
        endcase
    endfunction

    function void insert_fault();
        int index;

        case (fault)
            FAULT_PID:   bytes[0] ^= (8'h01 << $urandom_range(7));
            FAULT_CRC: begin
                index = $urandom_range(bytes.size() - 1, 1);
                bytes[index] ^= (8'h01 << $urandom_range(7));
            end
            FAULT_RXERR: err_index = $urandom_range(bytes.size() - 1);
            FAULT_SHORT: void'(bytes.pop_back());
            FAULT_LONG:  bytes.push_back($urandom_range(255));
            default: ;
        endcase
    endfunction

    virtual function void do_copy(uvm_object rhs);
        usb_rx_item other;

        super.do_copy(rhs);
        if (!$cast(other, rhs))
            `uvm_fatal("ITEM", "Copy from a different type")

        bytes       = other.bytes;
        err_index   = other.err_index;
        obs         = other.obs;
        rx_error    = other.rx_error;
        idle_before = other.idle_before;
        had_gap     = other.had_gap;
    endfunction

    virtual function string convert2string();
        string text = $sformatf("%s %0d byte(s):", obs.name(), bytes.size());

        foreach (bytes[i]) begin
            if (i == 8) begin
                text = {text, " ..."};
                break;
            end
            text = {text, $sformatf(" %02h", bytes[i])};
        end
        return {text, rx_error ? " RXError" : ""};
    endfunction

endclass

`endif
