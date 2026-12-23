`ifndef APB_ENVIRONMENT_SV
`define APB_ENVIRONMENT_SV
class apb_environment extends uvm_env;
	`uvm_component_utils(apb_environment)
//Class
	apb_agent 							agent;
	apb_scoreboard						scb;
	apb_coverage						cov;
	apb_reg_block						reg_model;
	apb_reg_adapter						reg_adapter;
	uvm_reg_predictor #(apb_seq_item)	reg_predictor;
//Constructor
	function new(string name="apb_env", uvm_component parent = null);
		super.new(name, parent);
	endfunction : new
//Build
	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
		agent = apb_agent::type_id::create("agent", this);
		scb	  = apb_scoreboard::type_id::create("scb", this);
		cov	  = apb_coverage::type_id::create("cov", this);
	  //Register Block
		reg_model = apb_reg_block::type_id::create("reg_model");
		reg_model.build();
		reg_model.reset();
	  //Adapter
	  	reg_adapter = apb_reg_adapter::type_id::create("reg_adapter");
	  //Predictor
		reg_predictor = uvm_reg_predictor#(apb_seq_item)::type_id::create("reg_predictor", this);
	endfunction : build_phase
//Connect
	virtual function void connect_phase(uvm_phase phase);
		super.connect_phase(phase);
		agent.ap.connect(scb.fifo.analysis_export);
		agent.ap.connect(cov.analysis_export);
	  //Register Block -> Sequencer
		reg_model.default_map.set_sequencer(agent.seqr, reg_adapter);		
	  //Predictor
	  	reg_model.default_map.set_auto_predict(0);
	  	reg_predictor.map = reg_model.default_map;
	  	reg_predictor.adapter = reg_adapter;
	  //Monitor -> Predictor
	  	agent.ap.connect(reg_predictor.bus_in);
	endfunction : connect_phase
endclass : apb_environment
`endif
