# USB 2.0 Packet Receiver Verification

A UVM 1.2 environment that verifies the packet receiver (`m_usb2_lnkrx`) of an open-source USB 2.0 controller. The receiver takes bytes from the UTMI+ PHY interface, checks the PID and CRC, and passes tokens, handshakes and data to the controller.

The design is [023_USB20_Controller](https://github.com/nguyenquanicd/023_USB20_Controller) by Nguyen Hung Quan (Apache License 2.0). It is not part of this repository; `sim/get_rtl.sh` downloads the verified version. This repository contains the testbench only. The rest of the controller is not covered.

## What Is Checked

| Packet | PID | Checks |
|---|---|---|
| Token | OUT, IN, SETUP, SOF, PING | Address and endpoint or frame number, CRC5, length |
| Split token | SPLIT | CRC5 over 19 bits, length |
| Extended token (LPM) | EXT, then a second token | Both fields, and that only the next packet is extended |
| Handshake | ACK, NAK, STALL, NYET, ERR | Length |
| Data | DATA0, DATA1, DATA2, MDATA | Payload, length, CRC16, 0 to 1024 bytes, babble above 1024 |

Faults in the traffic: wrong PID, wrong CRC, RXError, missing byte, extra byte, and bytes without RXActive.

## Architecture

```text
usb_rx_*_test
  usb_rx_env
    usb_rx_agent
      sequencer -> driver  ->  usb_rx_if (UTMI+)  ->  DUT  ->  usb_link_if
      monitor   <------------  usb_rx_if                          |
        +-> coverage                                              |
        +-> scoreboard (reference model)  <-  usb_link_monitor  <-+
  usb_rx_sva, attached to the DUT with bind
```

- The reference model predicts the result only from the bytes on the bus. It does not know which fault the driver used.
- The CRC functions of the testbench use the reflected form, not the form in the RTL. Seven packets with known CRC values check them.

## Files

```text
vip/    usb_rx_if.sv, usb_rx_vip_pkg.sv    reusable UTMI+ receive agent and sequences
env/    usb_link_if.sv, usb_rx_env_pkg.sv  output monitor, reference model, scoreboard, coverage
tests/  usb_rx_test_pkg.sv                 base test and eight tests
tb/     tb_top.sv, usb_rx_sva.sv, usb_rx_bind.sv
sim/    get_rtl.sh, filelist.f, run_xrun.sh, eda_testbench.sv
```

## Tests

| Test | Purpose |
|---|---|
| `usb_rx_smoke_test` | Seven packets with known CRC values |
| `usb_rx_token_test` | All 2048 frame numbers, tokens, split tokens, handshakes, EXT + LPM |
| `usb_rx_data_test` | Data sizes around every limit, and babble |
| `usb_rx_error_test` | Every fault on every packet type, each single-bit error of a token |
| `usb_rx_random_test` | Mixed traffic, length set by `+NUM_ITEMS=<n>` (600) |
| `usb_rx_reset_test` | Reset at eight points of a data packet |
| `usb_rx_full_test` | Known, token, data, error and random sequences in one run (default) |
| `usb_rx_issue_test` | Shows the differences below; it fails on the current RTL on purpose |

## Run

With Cadence Xcelium:

```bash
cd sim
bash get_rtl.sh
bash run_xrun.sh full 1
bash run_xrun.sh full 1 +define+USB_RX_16BIT
bash run_xrun.sh full 1 +define+USB_RX_PIPE
```

On EDA Playground: select UVM 1.2 and Xcelium, paste `sim/eda_testbench.sv` into `testbench.sv`, upload the other files as tabs, and use the run options `-access +rw -coverage all -covoverwrite +UVM_TESTNAME=usb_rx_full_test`.

`+UVM_VERBOSITY=UVM_HIGH` prints every packet and its result.

## Results

Cadence Xcelium 25.03 on EDA Playground, December 30, 2026:

| Test | Configuration | Seed | Packets | Mismatches | Functional coverage |
|---|---|---:|---:|---:|---:|
| full | 8-bit | default | 3848 | 0 | 100% |
| full | 16-bit | default | 3848 | 0 | 100% |
| full | 8-bit, pipeline | 3 | 3848 | 0 | 100% |
| full | 16-bit, pipeline | 7 | 3848 | 0 | 100% |
| smoke | 8-bit | default | 7 | 0 | not collected |
| reset | 8-bit | default | 56 | 0 | not collected |

The coverage does not count EXT tokens with a wrong CRC or RXError, because the RTL differs from the specification there. Code coverage was not reviewed.

### Injected Faults

Ten faults were put into a copy of the RTL, one at a time. The full test failed for each one.

| # | Fault | Found by |
|---:|---|---|
| 1 | PID check bits ignored | Scoreboard |
| 2 | Token CRC5 ignored | Scoreboard |
| 3 | Data CRC16 ignored in `dat_ok` | SVA, scoreboard |
| 4 | First CRC byte passed on as payload | Scoreboard |
| 5 | Babble limit one byte too high | Scoreboard |
| 6 | Bytes without RXActive not reported | SVA, scoreboard |
| 7 | Token with RXError accepted | SVA, scoreboard |
| 8 | Extended token not marked | Scoreboard |
| 9 | Split token length not checked | Scoreboard |
| 10 | CRC16 not restarted for a new packet | Scoreboard |

## Differences Between the RTL and the Specification

`usb_rx_issue_test` shows three cases. The design owner has not confirmed them yet.

| # | Case | Specification | RTL |
|---:|---|---|---|
| 1 | EXT token with a wrong CRC5 or length | `crc_err` event (section 9, ERR-002) | No error is reported |
| 2 | EXT token with RXError | Packet dropped (ERR-003) | EXT is still accepted, so the next token is marked as extended |
| 3 | Data packet above 1024 bytes with a correct CRC16 | Babble, packet dropped (section 9) | `o_dat_ok` is 1 together with `o_err_babble`; already listed as PB-06 in the design's review |

With `PARA_USB2_PIPE_RX = 1`, `o_rx_busy` rises one clock after RXActive. The specification does not define this delay, so the checker allows it.
