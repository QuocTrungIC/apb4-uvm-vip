`ifndef APB_PKG_SV
`define APB_PKG_SV
package apb_pkg;
  //Write - Read
	typedef enum bit {		
		APB_READ = 1'b0,
		APB_WRITE = 1'b1 
	} apb_write_e;
  //FSM-State
	typedef enum bit [1:0] {
		IDLE 	= 2'b00,
		SETUP 	= 2'b01,
		ACCESS 	= 2'b10
	} apb_state_e;
  //CSR Bank State
	typedef enum bit [31:0]{
		CTRL  	 = 32'h0000_0000,
		SEC_BASE = 32'h0000_0004,
		ERR_STAT = 32'h0000_0008,
		ERR_ADDR = 32'h0000_000C
	} apb_csr_e;
endpackage : apb_pkg
`endif
