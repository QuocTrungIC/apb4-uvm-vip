`ifndef APB_SVA_SV
`define APB_SVA_SV
module apb_sva (
	input logic 		PCLK, PRESETn,
	input logic 		PSEL, PENABLE,
	input logic			PWRITE,
	input logic	[31:0]	PWDATA,
	input logic	[31:0]	PADDR,
	input logic	[3:0]	PSTRB,
	input logic	[2:0]	PPROT,
	input logic			PREADY,
	input logic			PSLVERR,
	input logic			tz_en,
	input logic	[31:0]	sec_base_addr
);
//Property
  //1. Setup phase
  	property p_setup_to_access;
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && !PENABLE) |=> (PSEL && PENABLE);
  	endproperty
  //2. In Access phase: PWRITE, PWDATA, PADDR, PSTRB don't change
	property p_stable_access;
		@(posedge PCLK) disable iff (!PRESETn)
		(PSEL && PENABLE) |-> ($stable(PSEL) && $stable(PWRITE) && $stable(PADDR) && $stable(PWDATA) && $stable(PSTRB) && $stable(PPROT));
	endproperty
  //3. Checking the PSLVERR in the last Access phase
  	property  p_pslverr_check;
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && PENABLE && PREADY) |-> PSLVERR == (((PADDR <= 32'h0000_000F) || (tz_en && (PADDR >= sec_base_addr))) 
  													&& (PPROT[1] == 1'b1));
  													
  	endproperty
  //4. When in Access phase, PSLVERR mustn't rise
  	property  p_no_early_error;
  	  	@(posedge PCLK) disable iff (!PRESETn)
  	  	!(PSEL && PENABLE && PREADY) |-> !(PSLVERR);
  	endproperty
  //5. When slave want to read, strobe has to drop to '0
  	property p_rd_strobe;
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && !PWRITE) |-> (PSTRB == 4'b0000);
  	endproperty
//Assert
	a_setup_to_access: assert property (p_setup_to_access)
		 			else $error("[SVA ERROR] - PENABLE not rise up after SETUP");
		 			
	a_stable_access: assert property (p_stable_access)
	 				else $error("[SVA ERROR] - PWRITE/PADDR/PWDATA/PSTRB changed during ACCESS phase");

	a_pslverr_check: assert property (p_pslverr_check)
	 				else $error("[SVA ERROR] - PSLVERR doesn't rise up in the last Access phase with condition");

	a_no_early_error: assert property (p_no_early_error)
		 			else $error("[SVA ERROR] - PSLVERR rise up in Access phase");

	a_rd_strobe: assert property (p_rd_strobe)
		 			else $error("[SVA ERROR] - When Slave read the data, PSTRB doesn't drop to 4'b0000");	 				
//Cover
  //1. Write & Read
	c_apb_write: cover property(
		@(posedge PCLK) disable iff (!PRESETn)
		(PSEL && PENABLE && PWRITE && PREADY)
	);
	
	c_apb_read: cover property(
		@(posedge PCLK) disable iff (!PRESETn)
		(PSEL && PENABLE && !PWRITE && PREADY)
	);
  //2. Back to Back (B2B)
  	c_back_to_back: cover property(
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && PENABLE && PREADY) ##1 (PSEL && !PENABLE)
  	);
  //3. Strobe Write
	c_strb_onebit: cover property(
		@(posedge PCLK) disable iff (!PRESETn)
		(PSEL && PENABLE && PREADY && PWRITE && (PSTRB == 4'b0001))
	);
	
	c_strb_twobits: cover property(
		@(posedge PCLK) disable iff (!PRESETn)
		(PSEL && PENABLE && PREADY && PWRITE && (PSTRB == 4'b0011))
	);

	c_strb_fourbits: cover property(
		@(posedge PCLK) disable iff (!PRESETn)
		(PSEL && PENABLE && PREADY && PWRITE && (PSTRB == 4'b1111))
	);
  //4. Secure
  	c_scr_block: cover property(
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && PENABLE && PREADY && PSLVERR)
  	);
  //5. CSR Bank
  	c_csr_area: cover property(
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && PENABLE && PREADY && PWRITE && (PADDR <= 32'h0000_000F))
  	);

  	c_crtl_err: cover property(
  		@(posedge PCLK) disable iff (!PRESETn)
  		(PSEL && PENABLE && PREADY && PWRITE 
  		&& !tz_en && (PADDR <= 32'h0000_000F) && PSLVERR)
  	);
endmodule : apb_sva
`endif
