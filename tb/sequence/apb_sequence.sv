`ifndef APB_SEQUENCE_SV
`define APB_SEQUENCE_SV
class apb_sequence extends uvm_sequence #(apb_seq_item);
	`uvm_object_utils(apb_sequence)
//Constructor
	function new(string name = "apb_sequence");
		super.new(name);
	endfunction : new
//Task
	virtual task write_tx (bit [31:0] base_addr, bit [31:0] base_data,
						   bit [3:0] base_strb, bit base_pprot_ns);
		req = apb_seq_item::type_id::create("req");
		start_item(req);
		if (!req.randomize() with {
			pwrite  	== APB_WRITE;
			addr 		== base_addr;
			data		== base_data;
			pstrb		== base_strb;
			pprot[1]	== base_pprot_ns;
		}) `uvm_fatal(get_type_name(), "[APB Sequence - Write] | Randomize item unsuccessfull")
		finish_item(req);
	endtask : write_tx
	
	virtual task read_tx (bit [31:0] base_addr, bit base_pprot_ns);						   
		req = apb_seq_item::type_id::create("req");
		start_item(req);
		if (!req.randomize() with {
			pwrite  	== APB_READ;
			addr 		== base_addr;
			pprot[1]	== base_pprot_ns;
		}) `uvm_fatal(get_type_name(), "[APB Sequence - Read] | Randomize item unsuccessfull")
		finish_item(req);
	endtask : read_tx

endclass : apb_sequence
`endif
	
