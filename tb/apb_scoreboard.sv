`ifndef APB_SCOREBOARD_SV
`define APB_SCOREBOARD_SV
class apb_scoreboard extends uvm_scoreboard;
	`uvm_component_utils(apb_scoreboard)

	uvm_tlm_analysis_fifo #(apb_seq_item) fifo;
//Config
  //Mirrored - when PRESETn just rose up
  	bit 		tz_en_m 	= 1'b1;		//CTRL[0]
  	bit [7:0] 	sec_base_m 	= 8'h80; 	//SEC_BASE = {22'd0, 8'h80, 2'b00}
  	bit 		sec_err_m 	= 1'b0;		//ERR_STAT[0]
  	bit [31:0] 	err_addr_m 	= 32'h0; 	//ERR_ADDR[31:0]
  //Counter
	bit [31:0] mem [int];
	int write_trans		= 0;
	int read_trans 		= 0;
	int match			= 0;
	int mismatch		= 0;
	int slverr_mismatch	= 0;
	int total_trans 	= 0;
//Constructor
	function new(string name ="apb_scoreboard", uvm_component parent = null);
		super.new(name, parent);
	endfunction : new
//Buid
	virtual function void build_phase(uvm_phase phase);	
		super.build_phase(phase);
		fifo = new("fifo", this);
	endfunction : build_phase
//Run
	virtual task run_phase(uvm_phase phase);
		apb_seq_item item;
		forever begin
			fifo.get(item);
			check_transaction(item);
		end
	endtask : run_phase
//Report
	virtual function void report_phase(uvm_phase phase);
		super.report_phase(phase);
		`uvm_info(get_type_name(), " ===== SCOREBOARD REPORT =====", UVM_LOW)
		`uvm_info(get_type_name(), $sformatf("Total Transactions		:	%0d", total_trans	 ), UVM_LOW)
		`uvm_info(get_type_name(), $sformatf("Match Transactions		:	%0d", match		 	 ), UVM_LOW)
		`uvm_info(get_type_name(), $sformatf("Mismatch Transactions		:	%0d", mismatch	 	 ), UVM_LOW)
		`uvm_info(get_type_name(), $sformatf("Write Transactions		:	%0d", write_trans	 ), UVM_LOW)
		`uvm_info(get_type_name(), $sformatf("Read Transactions			:	%0d", read_trans 	 ), UVM_LOW)
		`uvm_info(get_type_name(), $sformatf("Slave Error Transactions	:	%0d", slverr_mismatch), UVM_LOW)
		if (slverr_mismatch == 0 && mismatch == 0  && match == read_trans && total_trans > 0)
			`uvm_info(get_type_name(), " ======>[PASSED] ", UVM_LOW)
		else 
			`uvm_error(get_type_name(), " ======>[FAILED]")		
	endfunction : report_phase
//Check
	virtual function void check_transaction(apb_seq_item item);	
	  //Initialization
		bit 		exp_slverr;
		bit [31:0] 	exp_data;
		
		bit 		is_csr;
		bit 		csr_violation;
		bit 		ram_violation;
	  //-------------------------------
		is_csr 			= (item.addr <= 32'h0000_000F);
		csr_violation 	= is_csr && (item.pprot[1] == 1'b1);
		ram_violation	= !(is_csr) && tz_en_m && (item.addr >= {22'd0, sec_base_m, 2'b00}) && (item.pprot[1] == 1'b1);
		exp_slverr 		= (csr_violation || ram_violation);
			
		total_trans++;		
	  //Slave Error
	  	if (exp_slverr != item.pslverr) begin
	  		slverr_mismatch++;
	  		`uvm_error(get_type_name(), $sformatf("[SLAVE ERROR MISMATCH] || Expected=%0b, Actual=%0b", 
	  			  				  				  						exp_slverr,  item.pslverr))
		end
	  //Write & Read - exp_slverr = 1'b1
		if (exp_slverr) begin
	  		sec_err_m = 1'b1;
	  		err_addr_m = item.addr;
	  	end	
	  //Write
	  	 if (item.pwrite == APB_WRITE) begin
	  	 	write_trans++;
	  	 	if(!mem.exists(item.addr)) 
	  	 		mem[item.addr] = 32'd0;
	  		if (!exp_slverr) begin	  
	  			if (is_csr) begin
	  				case (item.addr) 
	  					CTRL:		if (item.pstrb[0]) tz_en_m = item.data[0];
	  					SEC_BASE: 	begin
	  									if (item.pstrb[0] == 1'b1) 	sec_base_m[5:0] = item.data[7:2];
	  									if (item.pstrb[1] == 1'b1) 	sec_base_m[7:6] = item.data[9:8];
	  								end
	  					ERR_STAT:	if (item.pstrb[0] && item.data[0])	sec_err_m = 1'b0;
	  					default:	;
	  				endcase
	  				
	  			end else begin		//RAM
	    	  //Strobe
	  	  			for (int i = 0; i < 4; i++) begin
	  	  				if (item.pstrb[i] == 1)
	  	  					mem[item.addr][i*8 +: 8] = item.data[i*8 +: 8];	
	  	  			end	
	  	  		end
	  		end
	  	end		  		  		
	  //Read
	  	if (item.pwrite == APB_READ) begin
	  		read_trans++;
	  		if(!mem.exists(item.addr)) 
	  			mem[item.addr] = 32'd0;
	  	  	if (!exp_slverr) begin
	  			if (is_csr) begin
	  		  //CSR
	  				case (item.addr) 
	  					CTRL:		exp_data = {31'd0, tz_en_m};
	  					SEC_BASE: 	exp_data = {22'd0, sec_base_m, 2'b00};
	  					ERR_STAT:	exp_data = {31'd0, sec_err_m};
	  					ERR_ADDR:	exp_data = err_addr_m;
	  					default:	exp_data = '0;
	  				endcase
	  		  //RAM
	  			end else 
	  				exp_data = mem[item.addr];
	  		end else 	exp_data = '0;			//exp_slverr = 1'b1
	  	  //Compare
	  	 	if (item.data == exp_data)
	  	 		match++;
	  	 	else begin
	  	 		mismatch++;
	  	 		`uvm_error(get_type_name(), $sformatf("[SCB READ MISMATCH] || Addr=0x%08h | Expected=0x%08h, Actual=0x%08h",
	  	 													 					item.addr, exp_data, item.data))
	  	 	end
	  	end	
	endfunction : check_transaction
endclass : apb_scoreboard
`endif
