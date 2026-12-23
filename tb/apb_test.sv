`ifndef APB_TEST_SV
`define APB_TEST_SV
class apb_test extends uvm_test;
	`uvm_component_utils(apb_test)
//Class
	apb_environment 	env;
	apb_ral_seq			ral;
	
	apb_sequence		seq;
	apb_csr_seq			csr_seq;
	apb_strb_seq		strb_seq;
	apb_sec_seq			sec_seq;
	apb_rand_seq		rand_seq;
//Constructor
	function new(string name = "apb_test", uvm_component parent = null);
		super.new(name, parent);
	endfunction : new
//Build
	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
		env = apb_environment::type_id::create("env", this);
	endfunction : build_phase	 
//Elaboration
	virtual function void end_of_elaboration_phase(uvm_phase phase);
		super.end_of_elaboration_phase(phase);
		uvm_top.print_topology;
	endfunction : end_of_elaboration_phase
//Run
	virtual task run_phase (uvm_phase phase);
		phase.raise_objection(this);
	  //RAL
		ral = apb_ral_seq::type_id::create("ral");
		ral.reg_model 	= env.reg_model;
		ral.start(null);
	  //Sequence
		seq 		= apb_sequence::type_id::create("seq");
		csr_seq 	= apb_csr_seq::type_id::create("csr_seq");
		strb_seq 	= apb_strb_seq::type_id::create("strb_seq");
		sec_seq 	= apb_sec_seq::type_id::create("sec_seq");
		rand_seq 	= apb_rand_seq::type_id::create("rand_seq");
		
		csr_seq.start(env.agent.seqr);
		strb_seq.start(env.agent.seqr);
		sec_seq.start(env.agent.seqr);
		rand_seq.start(env.agent.seqr);
		
		phase.phase_done.set_drain_time(this, 50ns);
		phase.drop_objection(this);
	endtask : run_phase
endclass : apb_test
`endif
