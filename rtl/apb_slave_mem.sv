`timescale 1ns/1ps
import apb_pkg::*;

module apb_slave_mem#(
	parameter DATA_WIDTH  = 32,
	parameter ADDR_WIDTH  = 32,
	parameter STRB_WIDTH  = DATA_WIDTH / 8,
	parameter CSR_BANK	  = 32'h0000_000F
) (
	apb_if.DUT 			apb,
  //Internal
  	input  logic 		wait_en, 
	output logic 		wr_en, rd_en,
	
	output logic 		sec_violation,
	output apb_state_e 	current_state
);
  //Spec
    logic 		 tz_en;					// = CTRL[0]
	logic [7:0]	 sec_base_q;			// = SEC_BASE [9:2]
	logic 		 sec_err;				// = ERR_STAT[0]
	logic [31:0] err_addr;				// = ERR_ADDR[31:0]
  //Non-spec
  	logic 		 is_csr;
	logic 		 sec_area;
	logic 		 csr_sec_violation;
	logic 		 ram_sec_violation;
	
  	logic [DATA_WIDTH-1:0] mem [0:255];
//-----------------------------------------------------------------------------
//Assign
  //Secure violation
  	assign is_csr			 = (apb.PADDR <= CSR_BANK);
	assign sec_area 		 = (apb.PADDR > CSR_BANK) && (apb.PADDR >= {22'd0, sec_base_q, 2'b00});
	assign csr_sec_violation = is_csr && (apb.PPROT[1] == 1'b1);
	assign ram_sec_violation = tz_en && sec_area && (apb.PPROT[1] == 1'b1);
	
	assign sec_violation 	 = (csr_sec_violation || ram_sec_violation) && (current_state != IDLE);
	
  //----------------
    assign wr_en 		= !sec_violation && apb.PWRITE && apb.PREADY && (current_state == ACCESS);	
	assign rd_en 		= (!apb.PWRITE)  && (current_state == SETUP);
	assign apb.PSLVERR  = apb.PREADY && sec_violation && (current_state == ACCESS);
//FSM
  //Combinational FSM
	always_comb begin
		if (!apb.PSEL) 			current_state = IDLE;
		else if (!apb.PENABLE)	current_state = SETUP;
		else 					current_state = ACCESS;
	end 
  //Flip-Flop FSM
  	always_ff @(posedge apb.PCLK or negedge apb.PRESETn) begin
  		if (!apb.PRESETn) 					
  			apb.PREADY	<= 1'b0;
  		else if (current_state == SETUP)	
  			apb.PREADY 	<= !wait_en;
  		else if (current_state == ACCESS && !apb.PREADY)	
  			apb.PREADY 	<= 1'b1; 
  		else 								
  			apb.PREADY 	<= 1'b0;
  	end 
//DATAPATH
	always_ff @(posedge apb.PCLK or negedge apb.PRESETn) begin
		if (!apb.PRESETn) begin
			for (int i = 0; i < 256; i++) 
				mem[i] <= '0;
			apb.PRDATA 	<= '0;
			tz_en 	   	<= 1'b1;
			sec_base_q 	<= 8'h80; 		//{22'd0, 8'h80, 2'b00} = 32'h0000_0200
			sec_err    	<= 1'b0;
			err_addr   	<= '0;	
		end else begin
		  //Security
		  	if (current_state == ACCESS && apb.PREADY && sec_violation) begin
		  		sec_err 	<= 1'b1;
		  		err_addr 	<= apb.PADDR;
		  	end
		  //Write 
			if (wr_en) begin
				if (is_csr) begin
					case (apb.PADDR)
						CTRL:		if (apb.PSTRB[0]) 	tz_en <= apb.PWDATA[0];
						SEC_BASE: begin
									if (apb.PSTRB[0]) 
										sec_base_q[5:0] <= apb.PWDATA[7:2]; 
									if (apb.PSTRB[1]) 
										sec_base_q[7:6] <= apb.PWDATA[9:8];	
								  end	
						ERR_STAT:	if (apb.PSTRB[0] && apb.PWDATA[0])
										sec_err <= 1'b0;	
						default:	;
					endcase
				end else begin 
					for (int i = 0; i < STRB_WIDTH; i++) begin
						if (apb.PSTRB[i]) begin
							mem[apb.PADDR[9:2]][i*8 +: 8] <= apb.PWDATA[i*8 +: 8];
						end
					end
				end
		  //Read
			end else if (rd_en) begin
				if (!sec_violation) begin 
					if (is_csr) begin
						case (apb.PADDR)
							CTRL:		apb.PRDATA <= {31'd0, tz_en};
							SEC_BASE:	apb.PRDATA <= {22'd0, sec_base_q, 2'b00};
							ERR_STAT:	apb.PRDATA <= {31'd0, sec_err};
							ERR_ADDR:	apb.PRDATA <= err_addr;
							default:	apb.PRDATA <= '0;
						endcase
					end else
					apb.PRDATA <= mem[apb.PADDR[9:2]];
				end else 
					apb.PRDATA <= '0;				
			end
		end 		//End PRESETn = 1'b1
	end 
			
endmodule : apb_slave_mem
