`ifndef APB_TB_TOP_SV
`define APB_TB_TOP_SV
`timescale 1ns/1ps
module tb_top;
	import uvm_pkg::*;
	`include "uvm_macros.svh"
	import apb_tb_pkg::*;
//Instantiation
	logic PCLK;
	logic wait_en;
  //Interface
  	apb_if #(32, 32) apb_slave (PCLK);
  //DUT
  	apb_slave_mem dut (
  		.apb 			(apb_slave.DUT),
  		.wait_en		(wait_en),
  		.sec_violation	(sec_violation),
  		.current_state	(current_state),
  		.wr_en			(wr_en),
  		.rd_en			(rd_en)
  	);
  //Assertions
  	apb_sva u_sva (
  		.PCLK 		(apb_slave.PCLK),
  		.PRESETn	(apb_slave.PRESETn),
  		.PSEL		(apb_slave.PSEL),
 		.PENABLE 	(apb_slave.PENABLE),
     	.PWRITE  	(apb_slave.PWRITE),
     	.PWDATA  	(apb_slave.PWDATA),
     	.PADDR   	(apb_slave.PADDR),
     	.PSTRB   	(apb_slave.PSTRB),
     	.PPROT   	(apb_slave.PPROT),
     	.PREADY  	(apb_slave.PREADY),
     	.PSLVERR 	(apb_slave.PSLVERR),
     	.tz_en		(dut.tz_en),
     	.sec_base_addr ({22'd0, dut.sec_base_q, 2'b00})
  	);
//Initial
	initial begin
		PCLK = 1'b0;
		forever #5 PCLK = ~PCLK;
	end
//Reset
	initial begin
		apb_slave.PRESETn = 1'b0;
		#25;
		apb_slave.PRESETn = 1'b1;
	end
//Wait-state
	always @(posedge PCLK) begin
		if (!apb_slave.PRESETn) wait_en <= 1'b0;
		else 					wait_en <= $urandom_range(0, 1);
	end
//Test
	initial begin
		$dumpfile("dump.vcd");
		$dumpvars(0, tb_top);

		uvm_config_db#(virtual apb_if)::set(null, "*", "vif", apb_slave);
		run_test("apb_test");
	end
endmodule : tb_top
`endif
