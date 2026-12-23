`ifndef APB_COVERAGE_SV
`define APB_COVERAGE_SV
class apb_coverage extends uvm_subscriber #(apb_seq_item);
	`uvm_component_utils(apb_coverage)

	apb_seq_item	item;
//Covergroup
	option_per_instance = 1;
  //Functional Covergroup
	covergroup apb_cg;
		cp_pwrite : coverpoint item.pwrite {
			bins rd = {APB_READ};
			bins wr = {APB_WRITE};
		}
		cp_pstrb : coverpoint item.pstrb {
			bins strb_1b = {4'b0001}; 
			bins strb_2b = {4'b0011}; 
			bins strb_4b = {4'b1111}; 
			bins strb_rd = {4'b0000};
			bins other   = default;
		}
			
		cp_pprot_ns : coverpoint item.pprot[1] {
			bins non_sec = {1'b1};
			bins sec	 = {1'b0};
		}
		cp_region : coverpoint item.addr {
			bins csr 		= {[32'h0000_0000 : 32'h0000_000F]};
			bins ram_low 	= {[32'h0000_0010 : 32'h0000_01FC]};	
			bins ram_high 	= {[32'h0000_0200 : 32'h0000_03FF]};	
		}
			
		cp_pslverr : coverpoint item.pslverr {
			bins ok 		= {1'b0};
			bins violation 	= {1'b1};
		}
	  //Cross
		cx_access	: cross cp_region, cp_pwrite, cp_pprot_ns;
		cx_wr_pstrb	: cross cp_region, cp_pstrb iff (item.pwrite == APB_WRITE);
	endgroup :  apb_cg
//Constructor
	function new (string name = "apb_coverage", uvm_component parent = null);
		super.new(name, parent);
		apb_cg = new();
	endfunction : new
//Sample
	virtual function void write(apb_seq_item t);
		item = t;
		apb_cg.sample();
	endfunction : write
//Report
	virtual function void report_phase(uvm_phase phase);
		super.report_phase(phase);
		`uvm_info(get_type_name(), $sformatf("Functional Coverage : %0.2f%%", apb_cg.get_inst_coverage()), UVM_LOW)
	endfunction : report_phase
endclass : apb_coverage
`endif
