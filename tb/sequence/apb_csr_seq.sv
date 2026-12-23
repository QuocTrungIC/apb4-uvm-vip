`ifndef APB_CSR_SEQ_SV
`define APB_CSR_SEQ_SV
class apb_csr_seq extends apb_sequence;
	`uvm_object_utils(apb_csr_seq)
//Constructor
	function new (string name = "apb_csr_seq");
		super.new(name);
	endfunction : new
//Task
	virtual task body();
	  //CSR Reset
		read_tx(CTRL, 1'b0);
		read_tx(SEC_BASE, 1'b0);
		read_tx(ERR_STAT, 1'b0);
		read_tx(ERR_ADDR, 1'b0);
	  //CSR ReadWrite Reserved
		write_tx(CTRL, 32'hFFFF_FFFF, 4'b1111, 1'b0);
		read_tx(CTRL, 1'b0);
		write_tx(SEC_BASE, 32'hFFFF_FFFF, 4'b1111, 1'b0);
		read_tx(SEC_BASE, 1'b0);
	  //CSR Strobe
		write_tx(SEC_BASE, 32'h0000_0140, 4'b0001, 1'b0);
		read_tx(SEC_BASE, 1'b0);
		write_tx(SEC_BASE, 32'h0000_01FC, 4'b0010, 1'b0);
		read_tx(SEC_BASE, 1'b0);
		write_tx(CTRL, 32'h0, 4'b0000, 1'b0);
		read_tx(CTRL, 1'b0);
	  //CSR Secure Block (PPROT[1] = 1'b1)
	  	//Tz_en on/off
		write_tx(CTRL, 32'hCAFE_BABE, 4'b1111, 1'b1);	//tz_en = 0
		read_tx(CTRL, 1'b1);
		write_tx(CTRL, 32'h0000_0001, 4'b1111, 1'b1);	//tz_en = 1
		read_tx(CTRL, 1'b1);
		//Other CSR
		write_tx(SEC_BASE, 32'hCAFE_BABE, 4'b1111, 1'b1);	
		read_tx(SEC_BASE, 1'b1);
		write_tx(ERR_STAT, 32'hCAFE_BABE, 4'b1111, 1'b1);	
		read_tx(ERR_STAT, 1'b1);
		write_tx(ERR_ADDR, 32'hCAFE_BABE, 4'b1111, 1'b1);
		read_tx(ERR_ADDR, 1'b1);
	  //Dynamic Base: Secure_base doesn't be locked anymore
		write_tx(SEC_BASE, 32'h0000_0100, 4'b1111, 1'b0);
		write_tx(32'h0000_0100, 32'h0000_0100, 4'b1111, 1'b1);
		read_tx(32'h0000_0100, 1'b1);
		write_tx(32'h0000_00FC, 32'h1234_5678, 4'b1111, 1'b1);
		read_tx(32'h0000_00FC, 1'b1);
	  //CSR: Mode W1C & R0 (Reg: 0x008 - ERR_STAT & 0x00C - ERR_ADDR)
		write_tx(ERR_STAT, 32'h0, 4'b1111, 1'b0);				//Line 45 already active ERR_STAT register
		read_tx(ERR_STAT, 1'b0);
		write_tx(ERR_ADDR, 32'hDEAD_BEEF, 4'b1111, 1'b0);
		read_tx(ERR_ADDR, 1'b0);
		write_tx(ERR_STAT, 32'h0000_0001, 4'b1111, 1'b0);
		read_tx(ERR_STAT, 1'b0);
	  //TZ_Bypass: tz_en = 0
		write_tx(CTRL, 32'h0000_0000, 4'b1111, 1'b0);
		write_tx(32'h0000_0200, 32'hCAFE_BABE, 4'b1111, 1'b1);
		read_tx(32'h0000_0200, 1'b1);
		write_tx(CTRL, 32'hCAFE_BABE, 4'b1111, 1'b1);
		read_tx(CTRL, 1'b0);
		read_tx(32'h0000_0200, 1'b0);
	  //Reset!
	  	write_tx(CTRL, 32'h0000_0001, 4'b1111, 1'b0);
	  	write_tx(SEC_BASE, 32'h0000_0200, 4'b1111, 1'b0);
	  	write_tx(ERR_STAT, 32'h0000_0001, 4'b1111, 1'b0);
	endtask : body
endclass : apb_csr_seq
`endif
