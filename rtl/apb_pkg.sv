`ifndef APB_PKG_SV
`define APB_PKG_SV
package apb_pkg;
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
endpackage : apb_pkg
`endif
