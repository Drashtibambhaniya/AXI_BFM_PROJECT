`ifndef TEST_SEQUENCE_SV
`define TEST_SEQUENCE_SV

class cpu_base_sequence extends uvm_sequence #(cpu_sequence_item);

  `uvm_object_utils(cpu_base_sequence)

  cpu_sequence_item req;

  virtual fifo_interface.CPU_MON_MP vif;     // only used to wait for clocks

  function new(string name = "cpu_base_sequence");
    super.new(name);
  endfunction

  // get the interface before body() runs
  virtual task pre_body();
    if (!uvm_config_db#(virtual fifo_interface.CPU_MON_MP)::get(null, get_full_name(), "fifo_vif", vif))
      `uvm_fatal(get_type_name(), "Failed to get virtual interface")
  endtask


  task send_transaction(
    bit wr_en  = 1'b0,
    bit rd_en  = 1'b0,
    channel_e ch     = AW_CH,
    txn_id_e  txn_id = ID_0,
    len_e     len    = BURST_LEN1,
    size_e    size   = BYTE1,
    burst_e   burst  = FIXED,
    lock_e    lock   = NORMAL_ACCESS,
    cache_e   cache  = BUFFERABLE,
    prot_e    prot   = NORMAL_SECURE_DATA,
    bit [3:0] wstrb  = 4'b0000,
    bit [`ADR_WID-1:0] addr = '0,
    bit [`DW-1:0] wdata = '0
  );

    req = cpu_sequence_item::type_id::create("req");

    start_item(req);

    if (!req.randomize() with {
      this.wr_en  == local::wr_en;
      this.rd_en  == local::rd_en;
      this.ch     == local::ch;
      this.txn_id == local::txn_id;
      this.len    == local::len;
      this.size   == local::size;
      this.burst  == local::burst;
      this.lock   == local::lock;
      this.cache  == local::cache;
      this.prot   == local::prot;
      this.wstrb  == local::wstrb;
      this.addr   == local::addr;
      this.wdata  == local::wdata;
    }) begin
      `uvm_fatal(get_type_name(), "Randomization Failed")
    end

    req.build_fifo_packet();

    finish_item(req);

  endtask


  // write request : single beat, 4 bytes, INCR
  task write_packet(txn_id_e id, bit [`ADR_WID-1:0] addr, bit [`DW-1:0] data);
    send_transaction(1, 0, AW_CH, id, BURST_LEN1, BYTE4, INCR,
                     NORMAL_ACCESS, BUFFERABLE, NORMAL_SECURE_DATA,
                     4'b1111, addr, data);
  endtask

  // read request : single beat, 4 bytes, INCR
  // (a read request is also written into the WRITE FIFO, so wr_en = 1)
  task read_packet(txn_id_e id, bit [`ADR_WID-1:0] addr);
    send_transaction(1, 0, AR_CH, id, BURST_LEN1, BYTE4, INCR,
                     NORMAL_ACCESS, BUFFERABLE, NORMAL_SECURE_DATA,
                     4'b0000, addr);
  endtask

  // write request : any burst type, length and size
  task write_burst(txn_id_e id, bit [`ADR_WID-1:0] addr, bit [`DW-1:0] data,
                   len_e len, size_e size, burst_e burst);
    send_transaction(1, 0, AW_CH, id, len, size, burst,
                     NORMAL_ACCESS, BUFFERABLE, NORMAL_SECURE_DATA,
                     4'b1111, addr, data);
  endtask

  // read request : any burst type, length and size
  task read_burst(txn_id_e id, bit [`ADR_WID-1:0] addr,
                  len_e len, size_e size, burst_e burst);
    send_transaction(1, 0, AR_CH, id, len, size, burst,
                     NORMAL_ACCESS, BUFFERABLE, NORMAL_SECURE_DATA,
                     4'b0000, addr);
  endtask

  // write, collect its response, read the same place back, collect its response
  task write_then_read(txn_id_e id, bit [`ADR_WID-1:0] addr, bit [`DW-1:0] data,
                       len_e len = BURST_LEN1, size_e size = BYTE4, burst_e burst = INCR);
    write_burst(id, addr, data, len, size, burst);
    wait_clocks(100);
    read_response();                       // write response
    read_burst(id, addr, len, size, burst);
    wait_clocks(100);
    read_response();                       // read response
  endtask

  // wait n clocks (aligned to the clock)
  task wait_clocks(int n);
    repeat (n) @(vif.cpu_mon_cb);
  endtask

  // read one response word from the READ FIFO (rd_en for one cycle)
  task read_response();
    send_transaction(0, 1, AR_CH);
  endtask

  virtual task body();
  endtask

endclass : cpu_base_sequence


//==============================================================
// Write test : write, then read back the write response
//==============================================================
class cpu_write_sequence extends cpu_base_sequence;

  `uvm_object_utils(cpu_write_sequence)

  function new(string name = "cpu_write_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_packet(ID_0, 32'h0000_1000, 32'h1122_3344);
    wait_clocks(100);
    read_response();                       // write response
  endtask

endclass : cpu_write_sequence



class cpu_read_sequence extends cpu_base_sequence;

  `uvm_object_utils(cpu_read_sequence)

  function new(string name = "cpu_read_sequence");
    super.new(name);
  endfunction

  virtual task body();
    // setup
    write_packet(ID_0, 32'h0000_2000, 32'hAABB_CCDD);
    wait_clocks(100);
    read_response();                       // setup write response

    // read under test
    read_packet(ID_1, 32'h0000_2000);
    wait_clocks(100);
    read_response();                       // read response
  endtask

endclass : cpu_read_sequence


// Write-read test : write a value, read it back

class cpu_write_read_sequence extends cpu_base_sequence;

  `uvm_object_utils(cpu_write_read_sequence)

  function new(string name = "cpu_write_read_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_packet(ID_0, 32'h0000_1000, 32'h1122_3344);
    wait_clocks(100);
    read_response();                       // write response

    read_packet(ID_0, 32'h0000_1000);
    wait_clocks(100);
    read_response();                       // read response
  endtask

endclass : cpu_write_read_sequence


//==============================================================
// Functional tests
//
// Payload rule : the packet DATA field is `DW bits and the AXI bus
// is 32 bits, so (LEN+1) x (bytes per beat) = `DW/8.
// With `DW = 32 the legal combinations are:
//   1 beat  x 4 bytes  (BURST_LEN1, BYTE4)
//   2 beats x 2 bytes  (BURST_LEN2, BYTE2)
//   4 beats x 1 byte   (BURST_LEN4, BYTE1)
// Tests 1, 2, 4, 5, 6, 7, 8 are written for `DW = 32.
//==============================================================


// 1. INCR burst with every legal length / size combination
class cpu_incr_burst_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_incr_burst_sequence)
  function new(string name = "cpu_incr_burst_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_then_read(ID_1, 32'h0000_1000, 32'h1122_3344, BURST_LEN1, BYTE4, INCR);
    write_then_read(ID_2, 32'h0000_1100, 32'h5566_7788, BURST_LEN2, BYTE2, INCR);
    write_then_read(ID_3, 32'h0000_1200, 32'h99AA_BBCC, BURST_LEN4, BYTE1, INCR);
  endtask
endclass


// 2. FIXED, INCR and WRAP burst types with the same 4-byte payload
//    (WRAP start address is aligned to the wrap size, so it is legal)
class cpu_burst_type_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_burst_type_sequence)
  function new(string name = "cpu_burst_type_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_then_read(ID_1, 32'h0000_2000, 32'hF1F1_F1F1, BURST_LEN1, BYTE4, FIXED);
    write_then_read(ID_2, 32'h0000_2100, 32'h1234_5678, BURST_LEN2, BYTE2, INCR);
    write_then_read(ID_3, 32'h0000_2200, 32'hCAFE_BABE, BURST_LEN2, BYTE2, WRAP);
    write_then_read(ID_4, 32'h0000_2300, 32'hDEAD_BEEF, BURST_LEN4, BYTE1, WRAP);
  endtask
endclass


// 3. 128-bit payload : one packet carries 128 bits = 4 beats x 4 bytes
//    Run with DW=128 :  make run TEST=payload_128_test DW=128
//    FIXED writes all 4 beats to the same address, so use the same
//    value in every beat. INCR writes 4 addresses, so use 4 values.
class cpu_payload_128_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_payload_128_sequence)
  function new(string name = "cpu_payload_128_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_then_read(ID_1, 32'h0001_0000, 128'hA5A5_5A5A_A5A5_5A5A_A5A5_5A5A_A5A5_5A5A, BURST_LEN4, BYTE4, FIXED);
    write_then_read(ID_2, 32'h0001_0100, 128'h1111_1111_2222_2222_3333_3333_4444_4444, BURST_LEN4, BYTE4, INCR);
  endtask
endclass


// 4. Decoder fields : every PROT and CACHE value, different IDs.
//    The scoreboard checks that AWID/ARID, ADDR, LEN, SIZE, BURST,
//    LOCK, CACHE and PROT on the AXI bus match the request packet.
class cpu_decoder_field_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_decoder_field_sequence)
  function new(string name = "cpu_decoder_field_sequence");
    super.new(name);
  endfunction

  virtual task body();
    txn_id_e id;
    cache_e  cache;
    prot_e   prot;
    bit [`ADR_WID-1:0] addr;

    for (int p = 0; p < 8; p++) begin
      id    = txn_id_e'(p + 1);
      cache = cache_e'(p % 4);
      prot  = prot_e'(p);
      addr  = 32'h0000_8000 + p*4;

      send_transaction(1, 0, AW_CH, id, BURST_LEN1, BYTE4, INCR,
                       NORMAL_ACCESS, cache, prot, 4'b1111, addr, 32'h0F0F_0000 + p);
      wait_clocks(100);
      read_response();

      send_transaction(1, 0, AR_CH, id, BURST_LEN1, BYTE4, INCR,
                       NORMAL_ACCESS, cache, prot, 4'b0000, addr);
      wait_clocks(100);
      read_response();
    end
  endtask
endclass


// 5. Decoder markers : data and address bytes equal to SOP (AA) or EOP (53)
//    The decoder must find SOP/EOP only at their fixed positions.
class cpu_decoder_marker_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_decoder_marker_sequence)
  function new(string name = "cpu_decoder_marker_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_then_read(ID_1, 32'h0000_3000, 32'h0000_0000);   // all zero
    write_then_read(ID_2, 32'h0000_3004, 32'hFFFF_FFFF);   // all one
    write_then_read(ID_3, 32'h0000_3008, 32'h0053_0000);   // looks like a READ packet (data 00 + EOP)
    write_then_read(ID_4, 32'h0000_300C, 32'h5353_5353);   // EOP byte in every data byte
    write_then_read(ID_5, 32'h0000_3010, 32'hAAAA_AAAA);   // SOP byte in every data byte
    write_then_read(ID_6, 32'h0000_5300, 32'h1234_5678);   // EOP byte inside the address
    write_then_read(ID_7, 32'hAA00_0000, 32'h8765_4321);   // SOP byte inside the address
  endtask
endclass


// 6. Address corners
class cpu_address_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_address_sequence)
  function new(string name = "cpu_address_sequence");
    super.new(name);
  endfunction

  virtual task body();
    write_then_read(ID_1, 32'h0000_0000, 32'h0A0A_0A0A);   // lowest address
    write_then_read(ID_2, 32'hFFFF_FFFC, 32'h0B0B_0B0B);   // highest aligned address
    write_then_read(ID_3, 32'h0000_0FFC, 32'h0C0C_0C0C);   // last word of a 4KB page
    write_then_read(ID_4, 32'h8000_0000, 32'h0D0D_0D0D);   // MSB set
    write_then_read(ID_5, 32'h1234_5678, 32'h0E0E_0E0E);   // random-looking address
  endtask
endclass


// 7. Every transaction ID 0..15
class cpu_all_id_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_all_id_sequence)
  function new(string name = "cpu_all_id_sequence");
    super.new(name);
  endfunction

  virtual task body();
    for (int i = 0; i < 16; i++)
      write_then_read(txn_id_e'(i), 32'h0000_4000 + i*4, 32'hA000_0000 + i);
  endtask
endclass


// 8. Back-to-back : 8 writes with no wait, then 8 reads with no wait
class cpu_back_to_back_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_back_to_back_sequence)
  function new(string name = "cpu_back_to_back_sequence");
    super.new(name);
  endfunction

  virtual task body();
    for (int i = 0; i < 8; i++)
      write_burst(txn_id_e'(i), 32'h0000_6000 + i*4, 32'hB000_0000 + i, BURST_LEN1, BYTE4, INCR);
    wait_clocks(300);
    repeat (8) read_response();            // 8 write responses

    for (int i = 0; i < 8; i++)
      read_burst(txn_id_e'(i + 8), 32'h0000_6000 + i*4, BURST_LEN1, BYTE4, INCR);
    wait_clocks(300);
    repeat (8) read_response();            // 8 read responses
  endtask
endclass


// 9. FIFO corner cases
//    a. read the READ FIFO while it is empty -> empty must stay 1
//    b. write a request and read a response in the same clock
//    c. keep writing until the WRITE FIFO is full (4096 words)
class cpu_fifo_corner_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_fifo_corner_sequence)
  function new(string name = "cpu_fifo_corner_sequence");
    super.new(name);
  endfunction

  virtual task body();
    int full_seen = 0;

    // a. read while empty
    read_response();
    wait_clocks(2);
    if (vif.cpu_mon_cb.empty !== 1'b1)
      `uvm_error("FIFO", "READ FIFO: empty went to 0 after reading an empty FIFO (no data was written)")
    else
      `uvm_info("FIFO", "READ FIFO: empty stays 1 after reading an empty FIFO", UVM_LOW)

    // b. write and read in the same clock
    write_burst(ID_1, 32'h0000_A000, 32'h1357_9BDF, BURST_LEN1, BYTE4, INCR);
    wait_clocks(100);
    send_transaction(1, 1, AW_CH, ID_2, BURST_LEN1, BYTE4, INCR,       // wr_en = rd_en = 1
                     NORMAL_ACCESS, BUFFERABLE, NORMAL_SECURE_DATA,
                     4'b1111, 32'h0000_A004, 32'h2468_ACE0);
    wait_clocks(100);
    read_response();

    // c. fill the WRITE FIFO
    for (int i = 0; i < 4100; i++) begin
      write_burst(ID_15, 32'h0001_0000 + i*4, i, BURST_LEN1, BYTE4, INCR);
      if (vif.cpu_mon_cb.full === 1'b1) full_seen++;
    end
    `uvm_info("FIFO", $sformatf("WRITE FIFO: 4100 words written, full was seen %0d times", full_seen), UVM_LOW)
  endtask
endclass


// 10. Reset in the middle of traffic
//     a. write + read before reset (normal)
//     b. send a write and reset while it is in flight
//     c. after reset both FIFOs must be empty and not full
//     d. write + read after reset must work again
class cpu_reset_sequence extends cpu_base_sequence;
  `uvm_object_utils(cpu_reset_sequence)
  function new(string name = "cpu_reset_sequence");
    super.new(name);
  endfunction

  virtual task body();
    uvm_event dut_reset = uvm_event_pool::get_global("dut_reset");

    // a. before reset
    write_then_read(ID_1, 32'h0000_C000, 32'h1111_2222);

    // b. reset while a write is in flight
    write_burst(ID_2, 32'h0000_C004, 32'h3333_4444, BURST_LEN1, BYTE4, INCR);
    wait_clocks(5);
    `uvm_info(get_type_name(), "Applying reset in the middle of a write", UVM_LOW)
    dut_reset.trigger();                   // tb_top pulses reset, scoreboard clears
    wait_clocks(10);

    // c. FIFO flags after reset
    if (vif.cpu_mon_cb.empty !== 1'b1 || vif.cpu_mon_cb.full !== 1'b0)
      `uvm_error("RESET", $sformatf("After reset: empty=%0b full=%0b (expected empty=1 full=0)",
                                    vif.cpu_mon_cb.empty, vif.cpu_mon_cb.full))
    else
      `uvm_info("RESET", "After reset: empty=1 full=0", UVM_LOW)

    // d. after reset
    write_then_read(ID_3, 32'h0000_C008, 32'h5555_6666);
  endtask
endclass

`endif
