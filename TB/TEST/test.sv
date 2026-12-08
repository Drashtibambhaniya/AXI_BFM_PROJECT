class base_test extends uvm_test;

  `uvm_component_utils(base_test)

  environment       env;
  cpu_base_sequence cpu_seq;      // chosen by each test

  function new(string name = "base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    `uvm_info(get_type_name(), $sformatf("[%0t] BASE TEST BUILD_PHASE STARTED", $time), UVM_LOW)
    env = environment::type_id::create("env", this);
    `uvm_info(get_type_name(), $sformatf("[%0t] BASE TEST BUILD_PHASE COMPLETED", $time), UVM_LOW)
  endfunction

  task run_phase(uvm_phase phase);
    axi_fifo_vseq vseq;

    if (cpu_seq == null)
      `uvm_fatal(get_type_name(), "No CPU sequence chosen : create cpu_seq in the test's build_phase")

    phase.raise_objection(this);

    vseq = axi_fifo_vseq::type_id::create("vseq");
    vseq.cpu_seq = cpu_seq;
    vseq.start(env.vseqr);

    #200ns;                       // let the last response reach the scoreboard
    phase.drop_objection(this);
  endtask

endclass



class write_test extends base_test;
  `uvm_component_utils(write_test)

  function new(string name = "write_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_write_sequence::type_id::create("cpu_seq");
  endfunction
endclass


class read_test extends base_test;
  `uvm_component_utils(read_test)

  function new(string name = "read_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_read_sequence::type_id::create("cpu_seq");
  endfunction
endclass


class write_read_test extends base_test;
  `uvm_component_utils(write_read_test)

  function new(string name = "write_read_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_write_read_sequence::type_id::create("cpu_seq");
  endfunction
endclass


//==============================================================
// Functional tests
//==============================================================

class incr_burst_test extends base_test;
  `uvm_component_utils(incr_burst_test)

  function new(string name = "incr_burst_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_incr_burst_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class burst_type_test extends base_test;
  `uvm_component_utils(burst_type_test)

  function new(string name = "burst_type_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_burst_type_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class payload_128_test extends base_test;
  `uvm_component_utils(payload_128_test)

  function new(string name = "payload_128_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_payload_128_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class decoder_field_test extends base_test;
  `uvm_component_utils(decoder_field_test)

  function new(string name = "decoder_field_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_decoder_field_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class decoder_marker_test extends base_test;
  `uvm_component_utils(decoder_marker_test)

  function new(string name = "decoder_marker_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_decoder_marker_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class address_test extends base_test;
  `uvm_component_utils(address_test)

  function new(string name = "address_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_address_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class all_id_test extends base_test;
  `uvm_component_utils(all_id_test)

  function new(string name = "all_id_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_all_id_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class back_to_back_test extends base_test;
  `uvm_component_utils(back_to_back_test)

  function new(string name = "back_to_back_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_back_to_back_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class fifo_corner_test extends base_test;
  `uvm_component_utils(fifo_corner_test)

  function new(string name = "fifo_corner_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_fifo_corner_sequence::type_id::create("cpu_seq");
  endfunction
endclass

class reset_test extends base_test;
  `uvm_component_utils(reset_test)

  function new(string name = "reset_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_reset_sequence::type_id::create("cpu_seq");
  endfunction
endclass



class cross_cov_test extends base_test;
  `uvm_component_utils(cross_cov_test)

  function new(string name = "cross_cov_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cpu_seq = cpu_cross_cov_sequence::type_id::create("cpu_seq");
  endfunction
endclass
