`ifndef APB_RAL_SEQ_SV
`define APB_RAL_SEQ_SV
class apb_ral_seq extends uvm_sequence;	
	`uvm_object_utils(apb_ral_seq)

	apb_reg_block 	reg_model;
//Constructor
	function new (string name = "apb_ral_seq");
		super.new(name);
	endfunction : new
//Task
	virtual task body();
		uvm_status_e 			status;
		uvm_reg_data_t 			desired, mirrored;
		uvm_reg_bit_bash_seq	bash_seq;
		  	
		if (reg_model == null) 
			`uvm_fatal(get_type_name(), "APB Reg Block = NULL")
			
	  //Task 1: RAL Reset (After PRESETn = 1'b1, 4 Registers have to match)
	  	`uvm_info(get_type_name(), "[RAL - Task1] - RAL RESET | Start ", UVM_LOW)
		reg_model.ctrl.mirror(status, UVM_CHECK);
		reg_model.sec_base.mirror(status, UVM_CHECK);
		reg_model.err_stat.mirror(status, UVM_CHECK);
		reg_model.err_addr.mirror(status, UVM_CHECK);
		
	  //Task 2: RAL Bit_Bash (Check each bit)
		`uvm_info(get_type_name(), "[RAL - Task2] - RAL Bit_bash | Start ", UVM_LOW)
		bash_seq = uvm_reg_bit_bash_seq::type_id::create("bash_seq");
		bash_seq.model = reg_model;
		bash_seq.start(null);
		
	  //Task 3: RAL Func RW (Check Functional Register)	
	  	`uvm_info(get_type_name(), "[RAL - Task3] - RAL Func | Start ", UVM_LOW)
	  	//Functional: SEC_BASE
		reg_model.sec_base.write(status, 32'h0000_0100);
		reg_model.sec_base.mirror(status, UVM_CHECK);
		//Functional: ERR_ADDR (Check "RO")
		reg_model.err_addr.write(status, 32'hDEAD_BEEF);
		reg_model.err_addr.mirror(status, UVM_CHECK);
		
	  //Task 4: RAL Desired (Desired vs Mirrored)
	  	`uvm_info(get_type_name(), "[RAL - Task4] - RAL Desired | Start ", UVM_LOW)
	  	//Set
		reg_model.ctrl.set(32'h0000_0000);
		desired = reg_model.ctrl.get();
		mirrored  = reg_model.ctrl.get_mirrored_value();
		`uvm_info(get_type_name(), $sformatf("[RAL - Task4] - Before Update| Desired=0x%08h  Mirrored=0x%08h", 
																	desired, mirrored), UVM_LOW)
		//Update															
		reg_model.ctrl.update(status);
		desired = reg_model.ctrl.get();
		mirrored  = reg_model.ctrl.get_mirrored_value();
		`uvm_info(get_type_name(), $sformatf("[RAL - Task4] - After Update| Desired=0x%08h  Mirrored=0x%08h", 
															desired, mirrored), UVM_LOW)
															
	  //Task 5: RAL Cleanup (Clean the data to end up RAL)
	  	`uvm_info(get_type_name(), "[RAL - Task5] - RAL Cleanup ", UVM_LOW)
	  	reg_model.ctrl.write(status, 32'h0000_0001);
	  	reg_model.sec_base.write(status, 32'h0000_0200);
	  	`uvm_info(get_type_name(), " >>>>>>[RAL] - Completed ", UVM_LOW)
	endtask : body
endclass : apb_ral_seq
`endif
