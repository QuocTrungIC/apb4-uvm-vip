`ifndef APB_PKG_SV
`define APB_PKG_SV
package apb_pkg;
	import uvm_pkg::*;
	`include "uvm_macros.svh"
	//Write - Read
	typedef enum bit {		
		APB_READ = 1'b0,
		APB_WRITE = 1'b1 
	} apb_write_e;
	//State
	typedef enum bit [1:0] {
		IDLE 	= 2'b00,
		SETUP 	= 2'b01,
		ACCESS 	= 2'b10
	} apb_state_e;
	`include "apb_seq_item.sv"
	`include "apb_sequencer.sv"
	`include "apb_driver.sv"
	`include "apb_monitor.sv"
	`include "apb_agent.sv"	
	`include "apb_scoreboard.sv"	
	`include "apb_sequence.sv"	
	`include "apb_environment.sv"	
	`include "apb_test.sv"	
endpackage : apb_pkg
`endif
