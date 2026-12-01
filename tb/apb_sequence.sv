`ifndef APB_WRITE_READ_SEQ_SV
`define APB_WRITE_READ_SEQ_SV
class apb_sequence extends uvm_sequence #(apb_seq_item);
//Factory
	`uvm_object_utils(apb_sequence)
//Constructor
	function new(string name ="apb_sequence");
		super.new(name);
	endfunction : new
//Task
	virtual task body();
		bit [31:0] target_addr;
		bit [31:0] write_data;
		`uvm_info(get_type_name(), " >>> [SEQUENCE START] <<<", UVM_LOW);
		for (int i = 0; i < 10; i++) begin
			target_addr = 32'h0000_0010 + (i * 4);
			write_data 	= $urandom();
		//Write
		req = apb_seq_item::type_id::create($sformatf("wr_req_%0d", i));
		start_item(req);
		if(req.randomize() with {
			pwrite 	== APB_WRITE;
			addr 	== target_addr;
			data 	== write_data;
			pstrb 	== 4'b1111;
		}) else `uvm_fatal(get_type_name(), "Randomize Write Item Failed!")
		finish_item(req);		//to Driver
		
		//Read
		req = apb_seq_item::type_id::create($sformatf("rd_req_%0d", i));
		start_item(req);
		if(req.randomize() with {
			pwrite 	== APB_READ;
			addr 	== target_addr;
			pstrb 	== 4'h0;
		}) else `uvm_fatal(get_type_name(), "Randomize Read Item Failed!")
		finish_item(req);		//to Driver
		end 					//end loop
	`uvm_info(get_type_name(), " >>> [SEQUENCE COMPLETED]", UVM_LOW)
	endtask : body
endclass : apb_sequence
`endif
