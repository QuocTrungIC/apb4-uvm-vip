`ifndef APB_SEC_SEQ_SV
`define APB_SEC_SEQ_SV
class apb_sec_seq extends apb_sequence;
	`uvm_object_utils(apb_sec_seq)
//Cosntructor
	function new (string name = "apb_sec_seq");
		super.build(name);
	endfunction : new
//Task
	virtual task body();
		bit [31:0] addr_target;
		for (int i = 0; i < 10; i++) begin
		  //Secure Write
			req = apb_seq_item::type_id::create($sformatf("sec_wr_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite		== APB_WRITE;
				addr 		== 32'h0000_0200;
				pprot[1]	== 1'b0;
				pstrb		== 4'b1111;
			}) `uvm_fatal(get_type_name(), "[SECURE WRITE] | Randomize Item unsuccessfull");
			addr_target = req.addr;
			finish_item(req);
		  //Non-secure Write
			req = apb_seq_item::type_id::create($sformatf("ns_sec_wr_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite		== APB_WRITE;
				addr 		== addr_target;
				pprot[1]	== 1'b1;
			}) `uvm_fatal(get_type_name(), "[NON-SECURE WRITE] | Randomize Item unsuccessfull");
			finish_item(req);
		  //Non-secure Read
			req = apb_seq_item::type_id::create($sformatf("ns_sec_rd_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite		== APB_READ;
				addr 		== addr_target;
				pprot[1]	== 1'b1;
			}) `uvm_fatal(get_type_name(), "[NON-SECURE READ] | Randomize Item unsuccessfull");
			finish_item(req);
		  //Secure Read
			req = apb_seq_item::type_id::create($sformatf("sec_rd_%0d", i));
			start_item(req);
			if (!req.randomize() with{
				pwrite		== APB_READ;
				addr 		== addr_target;
				pprot[1]	== 1'b0;
			}) `uvm_fatal(get_type_name(), "[SECURE READ] | Randomize Item unsuccessfull");
			finish_item(req);
		end
	endtask : body
endclass : apb_sec_seq
`endif
