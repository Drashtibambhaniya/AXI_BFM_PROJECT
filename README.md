# AXI4 FIFO BFM - UVM Testbench

## 1. Project Overview

This project verifies a FIFO-to-AXI4 bridge using a UVM testbench.

The DUT works like this. The CPU writes a request packet into a write FIFO. A decoder inside the DUT reads the packet and passes the address, control and data to an AXI4 master. The AXI4 master performs the write or read on the AXI4 bus. When the AXI slave answers, the DUT builds a response packet and puts it into a read FIFO, from where the CPU reads it.

The testbench plays the role of the CPU on one side and the AXI slave on the other side. All checking is done on the CPU side: for every request packet written into the write FIFO, the scoreboard predicts the response packet that must come out of the read FIFO and compares it with what actually comes out.

The simulator is Synopsys VCS and the methodology is UVM 1.2. The AXI slave is modelled with an AXI4 slave AVIP.

---

## 2. File Structure

The project has three top-level folders: RTL, TB and Simulation.

**RTL** contains the DUT.

- Top_Module_AXI4.v is the DUT top. It connects the FIFOs, the decoder and the AXI4 master.
- design_fifo.v contains the write FIFO and the read FIFO.
- sync_fifo.v is the FIFO used for both of them.
- my_decoder.v reads packets from the write FIFO, decodes them and drives the AXI4 master.
- write_response_handler.v builds the write-response packet and writes it into the read FIFO.
- AXI_Master.v is the AXI4 master wrapper.
- AXI_MASTER_WRITE__CONTROL.v handles the AXI write channels (AW, W and B).
- AXI_MASTER_READ_Control.v handles the AXI read channels (AR and R).

**TB** contains the testbench, split into folders by role.

- TB/Top/tb_top.sv is the top module. It creates the clock and reset, instantiates the DUT and the interfaces, and starts the test.
- TB/Interface/fifo_if.sv is the interface between the CPU and the DUT FIFOs.
- TB/Packages/axi_fifo_test_pkg.sv is the package that includes all testbench files in the right order.
- TB/Packages/define.sv holds the width definitions.
- TB/Packages/typedef_enum.sv holds the enums used for ID, length, size, burst and other fields.
- TB/CPU contains the CPU agent: cpu_transaction.sv (sequence item), cpu_sequencer.sv, cpu_driver.sv, cpu_monitor.sv (write side), cpu_passive_monitor.sv (read side) and cpu_agent.sv.
- TB/Environment contains env.sv (the environment), Scoreboard.sv and virtual_sequencer.sv.
- TB/Sequence contains test_sequence.sv (the CPU sequences) and virtual_sequence.sv (which starts the AXI slave and the CPU sequence together).
- TB/TEST/test.sv contains the base test and all tests.
- TB/axi_avip contains the AXI4 slave AVIP.

**Simulation** contains the files needed to run.

- Makefile has the compile, run and debug commands.
- filelist.f is the compile file list.
- axi_avip.f is the file list for the AVIP.

---

## 3. Component Hierarchy

At the top is **tb_top**. It contains the FIFO interface (fifo_vif), the AXI interface (axi_vif), the DUT (Top_Module_AXI4) and the AXI slave BFM wrapper from the AVIP. tb_top calls run_test(), which creates the UVM test.

The **test** (write_test, read_test or write_read_test) extends base_test. The test contains the **environment** (env).

The **environment** contains four components:

- **cpu_agent**, the CPU agent. It contains the CPU sequencer (seqr), the CPU driver (drv), the write side monitor (mon) and the read side monitor (pmon).
- **axi_slave_agent**, the AXI slave agent from the AVIP. It contains its own write sequencer, read sequencer, driver proxy and monitor proxy.
- **vseqr**, the virtual sequencer. It only holds handles to the CPU sequencer and the two AXI slave sequencers.
- **sb**, the scoreboard.

The connections inside the environment are:

- The write side monitor (cpu_agent.mon) sends request packets to the scoreboard's req_imp port.
- The read side monitor (cpu_agent.pmon) sends response packets to the scoreboard's rsp_imp port.
- The AXI slave monitor sends AXI transactions to the scoreboard's aw, w, b, ar and r ports. These are only printed for debug.

When a test runs, it starts the virtual sequence (axi_fifo_vseq) on the virtual sequencer. The virtual sequence starts three sequences:

- the AVIP slave sequence for writes, on the AXI slave write sequencer,
- the AVIP slave sequence for reads, on the AXI slave read sequencer,
- the CPU sequence chosen by the test, on the CPU sequencer.

---

## 4. Testbench Components and Their Logic

### tb_top

tb_top generates the clock. The reset starts high, goes low, and then goes high again. It has to fall after time zero because the AXI slave AVIP waits for a falling edge on reset before it starts.

tb_top instantiates the DUT, the FIFO interface and the AXI interface, and puts both interfaces into uvm_config_db so that the driver, the monitors and the AVIP can get them. It then calls run_test(). The waveform is written to waveform.vcd.

### fifo_if (interface)

The interface carries the write FIFO signals (wr_en, wr_data and full) and the read FIFO signals (rd_en, rd_data and empty).

It has two clocking blocks. The driver uses cpu_driver_cb to drive wr_en, wr_data and rd_en. The monitors use cpu_mon_cb to sample all signals. Two modports, CPU_DRIVER_MP and CPU_MON_MP, give each side only the access it needs.

### cpu_transaction (sequence item)

The sequence item holds all fields of a request: transaction ID, address, length, size, burst type, lock, cache, protection, strobe and data, plus wr_en and rd_en.

Constraints keep the values legal: no reserved values, the address aligned to the transfer size, and zero data and strobe for read requests.

The function build_fifo_packet() turns the fields into the 128-bit word that is written into the write FIFO.

- A write request has SOP (8'hAA), ID, address, length, size, burst, lock, cache, protection, strobe, data and EOP (8'h53).
- A read request has the same header, but the data byte is 00 and is followed directly by EOP.

### cpu_driver

The driver gets items from the CPU sequencer and drives the FIFO interface.

- For a write request, it sets wr_en to 1 and drives the packet word on wr_data for one clock.
- For reading the read FIFO, it sets rd_en to 1 for one clock.

After every item it sets wr_en and rd_en back to 0 and waits 15 clocks.

### cpu_monitor (write side)

The write side monitor samples wr_en, wr_data and full on every clock and sends them to the scoreboard. The scoreboard only uses the words that were actually accepted by the FIFO, that is, when wr_en is 1 and full is 0.

### cpu_passive_monitor (read side)

The read side monitor sends every word that is popped from the read FIFO to the scoreboard.

The read FIFO output is registered. When the monitor sees rd_en equal to 1 and empty equal to 0 on one clock, the popped word only appears on rd_data on the next clock. The monitor remembers that a pop happened and takes rd_data on the following clock.

### cpu_agent

The agent creates the CPU sequencer, the driver and both monitors, and connects the driver to the sequencer.

### AXI slave AVIP

The AVIP plays the memory on the AXI side. For every AXI write from the DUT it accepts the address and data, stores the data, and returns a write response. For every AXI read it returns the stored data with a read response.

The AVIP driver only answers a transaction when it gets a sequence item. Because of this, the virtual sequence starts the AVIP's own slave sequence (axi4_slave_base_seq) twice: once for writes and once for reads. These run in the background for the whole test.

In the environment, the slave agent is configured as active, with the full address range, no wait states and in-order responses.

### scoreboard

The scoreboard compares at FIFO level. It uses three associative arrays:

- exp_wr_rsp, keyed by transaction ID, holds the expected write responses.
- exp_rd_rsp, keyed by transaction ID, holds the expected read responses.
- mem, keyed by address, holds the data written so far.

Its logic has four steps.

1. When a **write request** comes from the write side monitor, the scoreboard checks the EOP, stores the data in mem at that address, and stores the expected write response {SOP, ID, OKAY, EOP} in exp_wr_rsp for that ID.
2. When a **read request** comes from the write side monitor, the scoreboard takes the data from mem at that address and stores the expected read response {SOP, ID, data, OKAY, EOP} in exp_rd_rsp for that ID.
3. When a **response** comes from the read side monitor, the scoreboard checks whether it is a write response or a read response, takes the ID from the packet, finds the expected response with that ID, compares the whole packet, prints PASS or FAIL, and removes the entry.
4. At the **end of the test**, any expected response that is still left is reported as never received. A response whose ID was not expected is reported as unexpected.

If the data width is larger than 32 bits, a packet is spread over several FIFO words. The scoreboard collects the words of a packet before decoding or comparing it.

The AXI transactions from the AVIP monitor are not compared. They are only printed with the tag SCB_AXI, to help debugging when a FIFO-level check fails.

### virtual_sequencer

The virtual sequencer does not drive anything. It only holds handles to the CPU sequencer and the two AXI slave sequencers. The environment fills these handles in connect_phase.

### CPU sequences (test_sequence.sv)

cpu_base_sequence contains the code shared by all tests. It has four helper tasks:

- write_packet(id, addr, data) sends a write request.
- read_packet(id, addr) sends a read request.
- wait_clocks(n) waits for n clock cycles.
- read_response() reads one response from the read FIFO.

Each test has its own sequence built from these helpers.

- cpu_write_sequence sends one write, waits, and reads the write response.
- cpu_read_sequence first writes data to an address so the slave has something to return, reads that write response, then sends a read of the same address, waits, and reads the read response.
- cpu_write_read_sequence writes a value, reads the write response, reads the same address back, and reads the read response.

### virtual sequence (axi_fifo_vseq)

The virtual sequence is the same for every test. It starts the two AVIP slave sequences in the background, and then starts the CPU sequence that the test has chosen.

### Tests (test.sv)

base_test creates the environment. In its run phase it creates the virtual sequence, gives it the CPU sequence, starts it on the virtual sequencer, and waits a short time at the end so the last response can reach the scoreboard.

Each test only chooses its CPU sequence in build_phase. write_test uses cpu_write_sequence, read_test uses cpu_read_sequence and write_read_test uses cpu_write_read_sequence.

---

## 5. Flow of a Test

This is what happens when write_read_test runs.

1. tb_top starts the clock and reset and calls run_test.
2. The test builds the environment and chooses cpu_write_read_sequence.
3. The monitors are connected to the scoreboard, and the virtual sequencer gets its handles.
4. The test starts the virtual sequence. The virtual sequence starts the AXI slave sequences, so the slave can now answer.
5. The CPU sequence writes a value to an address. The driver puts the packet into the write FIFO, the write side monitor sends it to the scoreboard, and the scoreboard stores the data and the expected write response.
6. The DUT decodes the packet and does the AXI write. The slave stores the data and sends back a write response. The DUT puts the write-response packet into the read FIFO.
7. The CPU sequence waits and then reads the read FIFO. The read side monitor sends the word to the scoreboard, which compares it with the expected write response.
8. The CPU sequence sends a read of the same address. The scoreboard stores the expected read response with the data written in step 5.
9. The DUT does the AXI read, the slave returns the data, and the DUT should put the read-response packet into the read FIFO.
10. The CPU sequence reads the read FIFO, and the scoreboard compares the read response.
11. At the end, the scoreboard reports any response that never came and prints the PASS and FAIL count.

---

## 6. How to Run

All commands are run from the Simulation folder.

```
make run TEST=write_test        compile and run
make simm TEST=read_test         run without recompiling
make log                        show the important lines of run.log
make clean                      remove generated files
make help                       list all options
```

---

## 7. Adding a New Test

1. In test_sequence.sv, add a new sequence that extends cpu_base_sequence and write the steps in its body using the helper tasks.
2. In test.sv, add a new test that extends base_test and creates the new sequence in its build_phase.
3. Run it with make run TEST=<new test name>.

No change is needed in the environment, the scoreboard or the virtual sequence.
