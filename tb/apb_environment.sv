`ifndef APB_ENVIRONMENT_SV
`define APB_ENVIRONMENT_SV
class apb_environment extends uvm_env;
	`uvm_component_utils(apb_environment)

	apb_agent 		agent;
	apb_scoreboard	scb;
//Constructor
	function new(string name="apb_env", uvm_component parent = null);
		super.new(name, parent);
	endfunction : new
//Build
	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
		agent = apb_agent::type_id::create("agent", this);
		scb	  = apb_scoreboard::type_id::create("scb", this);
	endfunction : build_phase
//Connect
	virtual function void connect_phase(uvm_phase phase);
		super.connect_phase(phase);
		agent.ap.connect(scb.fifo.analysis_export);
	endfunction : connect_phase
endclass : apb_environment
`endif
