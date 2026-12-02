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
  		.apb 	(apb_slave.DUT)
  	);
  //Assertions
  	bind apb_if apb_sva u_sva (
  		.PCLK 		(PCLK),
  		.PRESETn	(PRESETn),
  		.PSEL		(PSEL),
 		.PENABLE 	(PENABLE),
     	.PWRITE  	(PWRITE),
     	.PWDATA  	(PWDATA),
     	.PADDR   	(PADDR),
     	.PSTRB   	(PSTRB),
     	.PREADY  	(PREADY),
     	.PSLVERR 	(PSLVERR)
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
