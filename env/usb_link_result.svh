`ifndef USB_LINK_RESULT_SVH
`define USB_LINK_RESULT_SVH

typedef enum {RES_NONE, RES_PID_ERROR, RES_TOKEN, RES_SPLIT, RES_HANDSHAKE, RES_DATA} usb_result_e;

// What the receiver reports for one packet. Used for expected and actual values.
class usb_link_result extends uvm_object;

    `uvm_object_utils(usb_link_result)

    usb_result_e kind;            // RES_NONE: no valid pulse, error flags only
    bit [3:0]    pid;
    bit [10:0]   field;
    bit          ext;             // extended token
    bit [10:0]   ext_field;       // fields of the EXT token before it
    byte_queue_t payload;
    int unsigned length;
    bit          data_ok;
    bit          crc_error;
    bit          rx_error;
    bit          babble;

    function new(string name = "usb_link_result");
        super.new(name);
    endfunction

    function bit has_event();
        return kind != RES_NONE || crc_error || rx_error || babble;
    endfunction

    virtual function string convert2string();
        return $sformatf("%s pid=%h field=%h ext=%b length=%0d ok=%b crc/rxerr/babble=%b%b%b",
            kind.name(), pid, field, ext, length, data_ok, crc_error, rx_error, babble);
    endfunction

    // Returns an empty string when the results match.
    function string difference(usb_link_result actual, bit check_babble_ok);
        string text;

        if (kind != actual.kind)
            return $sformatf("kind %s, expected %s", actual.kind.name(), kind.name());

        if (crc_error != actual.crc_error || rx_error != actual.rx_error || babble != actual.babble)
            text = $sformatf(" crc/rxerr/babble %b%b%b, expected %b%b%b;",
                actual.crc_error, actual.rx_error, actual.babble, crc_error, rx_error, babble);

        if (kind inside {RES_TOKEN, RES_HANDSHAKE, RES_DATA} && pid != actual.pid)
            text = {text, $sformatf(" PID %h, expected %h;", actual.pid, pid)};

        if (kind inside {RES_TOKEN, RES_SPLIT} && field != actual.field)
            text = {text, $sformatf(" field %h, expected %h;", actual.field, field)};

        if (kind == RES_TOKEN && ext != actual.ext)
            text = {text, $sformatf(" ext %b, expected %b;", actual.ext, ext)};

        if (kind == RES_TOKEN && ext && ext_field != actual.ext_field)
            text = {text, $sformatf(" EXT field %h, expected %h;", actual.ext_field, ext_field)};

        if (kind == RES_DATA) begin
            if (length != actual.length)
                text = {text, $sformatf(" length %0d, expected %0d;", actual.length, length)};
            if (data_ok != actual.data_ok && (!babble || check_babble_ok))
                text = {text, $sformatf(" data_ok %b, expected %b;", actual.data_ok, data_ok)};
            if (payload.size() != actual.payload.size())
                text = {text, $sformatf(" %0d payload bytes, expected %0d;",
                    actual.payload.size(), payload.size())};
            else
                foreach (payload[i])
                    if (payload[i] != actual.payload[i]) begin
                        text = {text, $sformatf(" payload[%0d] %h, expected %h;",
                            i, actual.payload[i], payload[i])};
                        break;
                    end
        end
        return text;
    endfunction

endclass

`endif
