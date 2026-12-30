`ifndef USB_RX_REF_MODEL_SVH
`define USB_RX_REF_MODEL_SVH

// Predicts the result of a packet from the bytes on the bus and the USB 2.0
// controller specification. It does not know which fault the driver used.
class usb_rx_ref_model extends uvm_object;

    `uvm_object_utils(usb_rx_ref_model)

    local bit        ext_pending;     // the next packet is an extended token
    local bit [10:0] ext_field;

    function new(string name = "usb_rx_ref_model");
        super.new(name);
    endfunction

    function void reset();
        ext_pending = 0;
    endfunction

    // The upper four bits of a PID byte are the complement of the lower four.
    static function bit pid_good(byte unsigned value);
        return value[7:4] == ~value[3:0];
    endfunction

    static function usb_kind_e format_of(usb_rx_item packet, bit extended);
        return extended ? KIND_SUB : kind_of(packet.bytes[0][3:0]);
    endfunction

    function usb_link_result predict(usb_rx_item packet);
        usb_link_result r     = usb_link_result::type_id::create("expected");
        int             count = packet.bytes.size() - 1;   // bytes after the PID
        bit             extended = ext_pending;
        bit             good;

        ext_pending = 0;
        r.rx_error  = packet.rx_error;
        r.pid       = packet.bytes[0][3:0];

        if (!pid_good(packet.bytes[0]))
            return r;

        case (format_of(packet, extended))
            KIND_TOKEN, KIND_SUB, KIND_EXT: begin
                good = (count == 2) && token_crc_good(packet);
                if (count >= 2)
                    r.field = {packet.bytes[2][2:0], packet.bytes[1]};
                r.crc_error = !good;
                if (good && !packet.rx_error) begin
                    if (format_of(packet, extended) == KIND_EXT) begin
                        ext_pending = 1;
                        ext_field   = r.field;
                    end
                    else begin
                        r.kind      = RES_TOKEN;
                        r.ext       = extended;
                        r.ext_field = ext_field;
                    end
                end
            end

            KIND_SPLIT: begin
                good = (count == 3) && split_crc_good(packet);
                r.crc_error = !good;
                if (good && !packet.rx_error) begin
                    r.kind  = RES_SPLIT;
                    r.field = {packet.bytes[2][2:0], packet.bytes[1]};
                end
            end

            KIND_HANDSHAKE: begin
                r.crc_error = (count != 0);
                if (count == 0 && !packet.rx_error)
                    r.kind = RES_HANDSHAKE;
            end

            KIND_DATA: predict_data(packet, count, r);

            default: ;
        endcase
        return r;
    endfunction

    local function bit token_crc_good(usb_rx_item packet);
        return packet.bytes[2][7:3] ==
            usb_crc5({8'h0, packet.bytes[2][2:0], packet.bytes[1]}, 11);
    endfunction

    local function bit split_crc_good(usb_rx_item packet);
        return packet.bytes[3][7:3] ==
            usb_crc5({packet.bytes[3][2:0], packet.bytes[2], packet.bytes[1]}, 19);
    endfunction

    local function void predict_data(usb_rx_item packet, int count, usb_link_result r);
        bit good;

        r.kind   = RES_DATA;
        r.length = (count > 2) ? count - 2 : 0;
        r.babble = (r.length > MAX_PAYLOAD);

        for (int i = 1; i <= r.length; i++)
            r.payload.push_back(packet.bytes[i]);

        if (count >= 2)
            good = ({packet.bytes[count], packet.bytes[count - 1]} ==
                    usb_crc16(packet.bytes, count - 2));

        r.crc_error = !good && !r.babble;
        r.data_ok   = good && !packet.rx_error && !r.babble;
    endfunction

endclass

`endif
