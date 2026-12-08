`ifndef CPU_SUBSCRIBER_SV
`define CPU_SUBSCRIBER_SV

class cpu_subscriber extends uvm_subscriber #(cpu_sequence_item);

  `uvm_component_utils(cpu_subscriber)

  // FIFO control
  bit cov_wr_en, cov_rd_en, cov_full;

  // request packet fields
  bit is_read;
  bit [3:0]   txn_id;
  bit [31:0]  addr;
  bit [3:0]   len;
  bit [2:0]   size;
  bit [1:0]   burst;
  bit [1:0]   lock;
  bit [1:0]   cache;
  bit [2:0]   prot;
  bit [3:0]   wstrb;
  bit [31:0]  wdata;


  covergroup fifo_cg;

    option.per_instance = 1;

    WRITE_ENABLE : coverpoint cov_wr_en {
      bins wr_en_active   = {1};
      bins wr_en_inactive = {0};
    }

    READ_ENABLE : coverpoint cov_rd_en {
      bins rd_en_active   = {1};
      bins rd_en_inactive = {0};
    }


    WRITE_x_READ : cross WRITE_ENABLE, READ_ENABLE;


  endgroup


  covergroup request_cg;

    option.per_instance = 1;

    CHANNEL : coverpoint is_read {
      bins AW_W_CHANNEL = {0};
      bins AR_CHANNEL   = {1};
    }

    TXN_ID : coverpoint txn_id {
      bins id[] = {[0:15]};
    }

    ADDR : coverpoint addr {
      bins zero      = {32'h0000_0000};
      bins low       = {[32'h0000_0001 : 32'h0000_0FFF]};
      bins page_end  = {32'h0000_0FFC};                     
      bins mid       = {[32'h0000_1000 : 32'hFFFF_FFFB]};
      bins max       = {32'hFFFF_FFFC};
    }

    LEN : coverpoint len {
      bins BEATS_1 = {4'd0};
      bins BEATS_2 = {4'd1};
      bins BEATS_4 = {4'd3};
      ignore_bins NOT_POSSIBLE = {4'd2, [4'd4 : 4'd15]};
    }

    // AXI data bus is 32 bits, so 1, 2 or 4 bytes per beat
    SIZE : coverpoint size {
      bins BYTE1 = {3'b000};
      bins BYTE2 = {3'b001};
      bins BYTE4 = {3'b010};
      ignore_bins wider_than_bus = {[3'b011 : 3'b111]};
    }

    BURST : coverpoint burst {
      bins FIXED = {2'b00};
      bins INCR  = {2'b01};
      bins WRAP  = {2'b10};
      ignore_bins RESERVED = {2'b11};
    }

    LOCK : coverpoint lock {
      bins NORMAL_ACCESS = {2'b00};
      ignore_bins NOT_TESTED = {2'b01, 2'b10, 2'b11};
    }


    CACHE : coverpoint cache {
      bins BUFFERABLE = {2'b00};
      ignore_bins NOT_TESTED = {[2'b01 : 2'b11]};
    }

    PROT : coverpoint prot {
      bins NORMAL_SECURE_DATA = {3'b000};
      ignore_bins NOT_TESTED = {[3'b001 : 3'b111]};
    }


    WSTRB : coverpoint wstrb iff (!is_read) {
      bins all_bytes = {4'b1111};
      bins one_byte  = {4'b0001, 4'b0010, 4'b0100, 4'b1000};
      bins two_bytes = {4'b0011, 4'b1100};
      bins no_byte   = {4'b0000};
    }

    // write requests only
    WDATA : coverpoint wdata iff (!is_read) {
      bins all_zero = {'0};
      bins all_one  = {'1};
      bins others   = {[32'h0000_0001 : 32'hFFFF_FFFE]};
    }

   
    CHANNEL_x_BURST : cross CHANNEL, BURST;

   
    BURST_x_LEN : cross BURST, LEN {
      ignore_bins WRAP_1_BEAT = binsof(BURST.WRAP) && binsof(LEN.BEATS_1);
    }

  endgroup


  function new(string name = "cpu_subscriber", uvm_component parent = null);
    super.new(name, parent);
    fifo_cg    = new();
    request_cg = new();
  endfunction


  function void write(cpu_sequence_item t);
    bit [127:0] word = t.wr_data;

    // FIFO control : every clock
    cov_wr_en = t.wr_en;
    cov_rd_en = t.rd_en;
    cov_full  = t.full;
    fifo_cg.sample();

    // request fields : only when a packet header goes into the write FIFO
    if (t.wr_en && !t.full && word[127:120] == 8'hAA) begin
      is_read = (word[63:56] == 8'h00) && (word[55:48] == 8'h53) && (word[47:0] == '0);
      txn_id  = word[119:116];
      addr    = word[115:84];
      len     = word[83:80];
      size    = word[79:77];
      burst   = word[76:75];
      lock    = word[74:73];
      cache   = word[72:71];
      prot    = word[70:68];
      wstrb   = word[67:64];
      wdata   = word[63:32];
      request_cg.sample();
    end
  endfunction


  function void report_phase(uvm_phase phase);
    `uvm_info("COVERAGE", $sformatf("FIFO control coverage = %0.2f %%", fifo_cg.get_inst_coverage()),    UVM_NONE)
    `uvm_info("COVERAGE", $sformatf("Request coverage      = %0.2f %%", request_cg.get_inst_coverage()), UVM_NONE)
  endfunction

endclass : cpu_subscriber

`endif
