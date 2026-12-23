`ifndef APB_STRB_SEQ_SV
`define APB_STRB_SEQ_SV
class apb_strb_seq extends apb_sequence;
	`uvm_object_utils(apb_strb_seq)
//Constructor
	function new (string name = "apb_strb_seq");
		super.new(name);
	endfunction : new
//Task
	virtual task body();	
		bit [31:0] addr_target;
		for (int i = 0; i < 10; i++) begin
		  //Write
			req = apb_seq_item::type_id::create($sformatf("wr_req_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite 		== APB_WRITE;
				addr 		>= 32'h0000_0200;
				pprot[1]	== 1'b0;
				pstrb		== 4'b1111;
			}) `uvm_fatal(get_type_name(), "[APB STROBE - WRITE] | Randomize Item unsucessfull")
			addr_target = req.addr;
			finish_item(req);
		  //Overwrite
			req = apb_seq_item::type_id::create($sformatf("ov_wr_req_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite 		== APB_WRITE;
				addr 		== addr_target;
				pprot[1]	== 1'b0;
			}) `uvm_fatal(get_type_name(), "[APB STROBE - OVER WRITE] | Randomize Item unsucessfull")
			finish_item(req);
		  //Read
			req = apb_seq_item::type_id::create($sformatf("rd_req_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite 		== APB_READ;
				addr 		== addr_target;
				pprot[1]	== 1'b0;
			}) `uvm_fatal(get_type_name(), "[APB STROBE - READ] | Randomize Item unsucessfull")
			finish_item(req);		  
		end
	endtask : body
endclass : apb_strb_seq
`endif
