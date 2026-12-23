`ifndef APB_RAND_SEQ_SV
`define APB_RAND_SEQ_SV
class apb_rand_seq extends apb_sequence;
	`uvm_object_utils(apb_rand_seq)
//Constructor
	function new(string name = "apb_rand_seq");
		super.new(name);
	endfunction : new
//Task
	virtual task body();
		bit [31:0] addr_target;
		bit [31:0] data_target;
	  	for (int i = 0; i < 200; i++) begin
	  		addr_target = 32'h0000_0010 + (i * 4);
	  		data_target = $urandom();
	  	  //Write
	  	  	req = apb_seq_item::type_id::create("req");
	  	  	start_item(req);
	  	  	if (!req.randomize() with {
	  	  		pwrite 	== APB_WRITE;
	  	  		addr 	== addr_target;
	  	  		data 	== data_target;
	  	  	}) `uvm_fatal(get_type_name(), "[APB RAND SEQ - WRITE] | Randomize Item unsuccessful")
	  	  	finish_item(req);
	  	  //Read
	  	  	req = apb_seq_item::type_id::create("req");
	  	  	start_item(req);
	  	  	if (!req.randomize() with {
	  	  		pwrite 	== APB_READ;
	  	  		addr 	== addr_target;
	  	  	}) `uvm_fatal(get_type_name(), "[APB RAND SEQ - READ] | Randomize Item unsuccessful")
	  	  	finish_item(req);  	  	
		end
	endtask : body
endclass : apb_rand_seq
`endif
