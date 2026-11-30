`timescale 1ns/1ps
import apb_pkg::*;

module apb_slave_mem#(
	parameter DATA_WIDTH = 32,
	parameter ADDR_WIDTH = 32,
	parameter STRB_WIDTH = DATA_WIDTH / 8
)(
	apb_if.DUT 			apb,
  //Internal
  	input  logic 		wait_en, 
	output logic 		wr_en, rd_en,
	output apb_state_e 	current_state
);
  	apb_state_e 		next_state;
  	logic [DATA_WIDTH-1:0] mem [0:255];
//-----------------------------------------------------------------------------
	assign apb.PSLVERR = 1'b0;		//In this exercise, this circuit don't care about Flag Slave Error
	assign wr_en = apb.PWRITE && apb.PREADY && (current_state == ACCESS);
	assign rd_en = (!apb.PWRITE)  && (current_state == SETUP);
//FSM
  //Combinational FSM
	always_comb begin
		if (!apb.PSEL) 			current_state = IDLE;
		else if (!apb.PENABLE)	current_state = SETUP;
		else 					current_state = ACCESS;
	end : 
  //Flip-Flop FSM
  	always_ff @(posedge apb.PCLK or negedge apb.PRESETn) begin
  		if (!apb.PRESETn) 					
  			apb.PREADY <= 1'b0;
  		else if (current_state == SETUP)	
  			apb.PREADY <= !wait_en;
  		else if (current_state == ACCESS && !apb.PREADY)	
  			apb.PREADY <= 1'b1; 
  		else 								
  			apb.PREADY <= 1'b0;
  	end 
//DATAPATH
	always_ff @(posedge apb.PCLK or negedge apb.PRESETn) begin
		if (!apb.PRESETn) begin
			for (int i = 0; i < 256; i++) 
				mem[i] <= '0;
			apb.PRDATA <= '0;
		end else begin
			if (wr_en) begin
				for (int i = 0; i < STRB_WIDTH; i++) begin
					if (apb.PSTRB[i]) begin
						mem[apb.PADDR[9:2]][i*8 +: 8] <= apb.PWDATA[i*8 +: 8];
					end
				end
			end else if (rd_en) begin
				apb.PRDATA <= mem[apb.PADDR[9:2]];
			end
		end
	end : Datapath
			
endmodule : apb_slave_mem
