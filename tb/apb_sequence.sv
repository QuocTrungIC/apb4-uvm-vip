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
		`uvm_info(get_type_name(), " >>> [SEQUENCE START] <<<", UVM_LOW);
		byte_strb();
		scr_zone();
		wr_rd();
		`uvm_info(get_type_name(), " >>> [SEQUENCE COMPLETED]", UVM_LOW)
	endtask : body
	
	virtual task byte_strb();		//Directed Byte-Strobe but Address has to <= Secure_zone (Addr = 0x0000_0200)
		/*Base Write: Fill mem[i] with addr < Secure_base (strobe will fully replace old data in that mem[i]) and lock the "target_addr" which helps Overwrite&Read
		  Overwrite : Write data 
		  Read		: Read data
		*/
		bit [31:0] target_addr;
		
		for (int i = 0; i < 20; i++) begin

			//Base Write
			req = apb_seq_item::type_id::create($sformatf("wr_base_%0d", i));
			start_item(req);
			if (!req.randomize() with {
				pwrite		== APB_WRITE;
				addr   		< 32'h0000_0200;
				pprot[1] 	== 1'b0;
				pstrb		== 4'b1111;
			}) `uvm_fatal(get_type_name(), "Randomize Base Write Failed!")
			target_addr = req.addr;
			finish_item(req);
			
		  //Overwrite
			req = apb_seq_item::type_id::create($sformatf("wr_strb_%0d", i));
			start_item(req);
			if (!req.randomize() with {
				pwrite		== APB_WRITE;
				addr   		== target_addr;
				pprot[1] 	== 1'b0;
			}) `uvm_fatal(get_type_name(), "Randomize Write Strobe Failed!")
			finish_item(req);
			
		  //Read
			req = apb_seq_item::type_id::create($sformatf("rd_strb_%0d", i));
			start_item(req);
			if (!req.randomize() with {
				pwrite		== APB_READ;
				addr   		== target_addr;
				pprot[1] 	== 1'b0;
			}) `uvm_fatal(get_type_name(), "Randomize Read Strobe Failed!")
			finish_item(req);
		end
	endtask : byte_strb

	virtual task scr_zone();		//Directed Attack (Address > Secure_zone)
		/*Secure write: fill mem[i] with data != 0 and set target_addr which >= Secure_base
		  Non-Secure write: write when Protective active
		  Non-Secure read: read when Protective active
		  Secure read: read when Proctective passive
		*/
		bit [31:0] target_addr; 
		for (int i = 0; i < 10; i++) begin
		
			//Secure write - Config
			req = apb_seq_item::type_id::create($sformatf("scr_wr_%0d", i));	
			start_item(req);
			if (!req.randomize() with {
				pwrite 		== APB_WRITE;
				addr 		>=  32'h0000_0200;
				pprot[1] 	== 1'b0;
				pstrb		== 4'b1111;
			}) `uvm_fatal(get_type_name(), "Randomize Secure Write  Failed!")
			target_addr = req.addr;
			finish_item(req);

			//Non-secure write
			req = apb_seq_item::type_id::create($sformatf("n_scr_wr_%0d", i));	
			start_item(req);
			if (!req.randomize() with {
				pwrite 		== APB_WRITE;
				addr 		== target_addr;
				pprot[1] 	== 1'b1;
			}) `uvm_fatal(get_type_name(), "Randomize Non-Secure Write Failed!")
			finish_item(req);

			//Non-secure read
			req = apb_seq_item::type_id::create($sformatf("n_scr_rd_%0d", i));	
			start_item(req);
			if (!req.randomize() with {
				pwrite 		== APB_READ;
				addr 		== target_addr;
				pprot[1] 	== 1'b1;
			}) `uvm_fatal(get_type_name(), "Randomize Non-Secure Read Failed!")
			finish_item(req);

			//Secure read
			req = apb_seq_item::type_id::create($sformatf("scr_rd_%0d", i));	
			start_item(req);
			if (!req.randomize() with {
				pwrite 		== APB_READ;
				addr 		== target_addr;
				pprot[1] 	== 1'b0;
			}) `uvm_fatal(get_type_name(), "Randomize Secure Read Failed!")
			finish_item(req);
			
		end
	endtask : scr_zone
	
	virtual task wr_rd();			//Write & Read Data
		bit [31:0] target_addr;
		bit [31:0] write_data;
		for (int i = 0; i < 200; i++) begin				//Total transaction = 500 (20*3 + 10*4 + 200*2)
			target_addr = 32'h0000_0010 + (i * 4);
			write_data 	= $urandom();
		//Write
		req = apb_seq_item::type_id::create($sformatf("wr_req_%0d", i));
		start_item(req);
		if(!req.randomize() with {
			pwrite 	== APB_WRITE;
			addr 	== target_addr;
			data 	== write_data;
		}) `uvm_fatal(get_type_name(), "Randomize Write Item Failed!")
		finish_item(req);		
		
		//Read
		req = apb_seq_item::type_id::create($sformatf("rd_req_%0d", i));
		start_item(req);
		if(!req.randomize() with {
			pwrite 	== APB_READ;
			addr 	== target_addr;
		})`uvm_fatal(get_type_name(), "Randomize Read Item Failed!")
		finish_item(req);		
		end 					
	endtask : wr_rd

endclass : apb_sequence
`endif
