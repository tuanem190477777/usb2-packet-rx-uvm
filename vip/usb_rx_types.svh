`ifndef USB_RX_TYPES_SVH
`define USB_RX_TYPES_SVH

// Compile with +define+USB_RX_16BIT for the 16-bit UTMI+ interface.
`ifdef USB_RX_16BIT
localparam int LANES = 2;
`else
localparam int LANES = 1;
`endif

localparam int MAX_PAYLOAD = 1024;

typedef byte unsigned byte_queue_t[$];

typedef enum bit [3:0] {
    PID_EXT   = 4'h0, PID_OUT   = 4'h1, PID_ACK   = 4'h2, PID_DATA0 = 4'h3,
    PID_PING  = 4'h4, PID_SOF   = 4'h5, PID_NYET  = 4'h6, PID_DATA2 = 4'h7,
    PID_SPLIT = 4'h8, PID_IN    = 4'h9, PID_NAK   = 4'hA, PID_DATA1 = 4'hB,
    PID_ERR   = 4'hC, PID_SETUP = 4'hD, PID_STALL = 4'hE, PID_MDATA = 4'hF
} usb_pid_e;

// Packet format. KIND_SUB is the extended token that follows an EXT token.
typedef enum {KIND_TOKEN, KIND_SPLIT, KIND_EXT, KIND_SUB, KIND_HANDSHAKE, KIND_DATA} usb_kind_e;

// Fault that the driver puts into a packet.
typedef enum {FAULT_NONE, FAULT_PID, FAULT_CRC, FAULT_RXERR, FAULT_SHORT, FAULT_LONG} usb_fault_e;

// What the input monitor saw.
typedef enum {OBS_PID, OBS_STRAY, OBS_PACKET} usb_obs_e;

function automatic usb_kind_e kind_of(bit [3:0] pid);
    case (pid)
        PID_OUT, PID_IN, PID_SETUP, PID_SOF, PID_PING: return KIND_TOKEN;
        PID_SPLIT:                                     return KIND_SPLIT;
        PID_EXT:                                       return KIND_EXT;
        PID_DATA0, PID_DATA1, PID_DATA2, PID_MDATA:    return KIND_DATA;
        default:                                       return KIND_HANDSHAKE;
    endcase
endfunction

// CRC5 and CRC16 in the reflected form (LSB first). The RTL shifts the other
// way, so the testbench does not repeat the same code.
function automatic bit [4:0] usb_crc5(bit [18:0] value, int width);
    bit [4:0] crc = 5'h1F;
    for (int i = 0; i < width; i++)
        crc = (crc >> 1) ^ ((crc[0] ^ value[i]) ? 5'h14 : 5'h00);
    return ~crc;
endfunction

// CRC16 of the first count bytes after the PID (index 0 is the PID).
function automatic bit [15:0] usb_crc16(byte_queue_t bytes, int count);
    bit [15:0] crc = 16'hFFFF;
    for (int i = 1; i <= count; i++) begin
        crc ^= bytes[i];
        repeat (8)
            crc = (crc >> 1) ^ (crc[0] ? 16'hA001 : 16'h0000);
    end
    return ~crc;
endfunction

`endif
