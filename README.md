# Design Project Part 1 – SPI Master

## Overview

In this project, I designed and verified a 16-bit Serial Peripheral Interface (SPI) master using Verilog in Vivado. The SPI master operates in Mode 3 (CPOL = 1 and CPHA = 1) and supports full-duplex communication with a configurable clock divider. The design was completed and tested entirely through simulation in Vivado.

## Design Summary

I began by creating four individual modules consisting of a clock divider, shift register, chip select controller, and finite state machine (FSM). The clock divider controls the timing of the SPI clock, while the shift register handles transmitting and receiving 16-bit data. The chip select controller enables communication with the peripheral, and the FSM controls the overall transfer process. I then instantiated all four modules into a top-level module called spi_master.

## Verification and Results

I created individual testbenches for each module to verify their functionality before integrating them into the top-level SPI master. I tested the clock divider using different divider values and checked that the falling and rising edge enable signals alternated correctly. I then tested the shift register by transmitting 0xA5C3 and supplying 0xFF00 as the incoming data.

Next, I verified that the chip select signal went low when asserted and returned high when deasserted. I also tested the FSM to check that it controlled the transfer sequence and ignored additional start requests while busy.

Lastly, I created a testbench for the complete SPI master to simulate a 16-bit transfer. The testbench transmitted 0xA5C3 through MOSI and supplied 0x1940 through MISO. Additional test cases included consecutive transfers and attempting to start a transfer while the SPI master was disabled.

### Clock Divider Waveform

![Clock Divider](SPI_part1_SS/SPI_clk_div.png)

### Shift Register Waveform

![Shift Register](SPI_part1_SS/SPI_Shift_reg.png)

### Chip Select Controller Waveform

![Chip Select Controller](SPI_part1_SS/SPI_cs_ctrl.png)

### Finite State Machine Waveform

![FSM](SPI_part1_SS/SPI_FSM.png)

### SPI Master Waveform

![SPI Master](SPI_part1_SS/SPI_Master.png)

## References

- ECE 520/L Design Project Part 1 – SPI Master Lab Manual
- ChatGPT
