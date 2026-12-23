`ifndef APB_REG_ADAPTER_SV
`define APB_REG_ADAPTER_SV
class apb_reg_adapter extends uvm_reg_adapter;
	`uvm_object_utils(apb_reg_adapter)
//Constructer
	function new (string name = "apb_reg_adapter");
		super.new(name);
		supports_byte_enable = 0;
		provides_responses = 0;
	endfunction : new
//Reg2bus: Reg_block -> Adapter
	virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
		apb_seq_item 	item;
		item = apb_seq_item::type_id::create("item");
	  //--------------------------------------------------------------
		item.pwrite = (rw.kind == UVM_WRITE) ? APB_WRITE : APB_READ;
		item.addr	= rw.addr;
		item.data	= rw.data;
		item.pstrb	= (rw.kind == UVM_WRITE) ? 4'b1111 : 4'b0000;
		item.pprot	= 3'b000;

		`uvm_info(get_type_name(), $sformatf("[ADAPTER - Reg2Bus] %s | Addr=0x%08h Data=0x%08h | Strobe=%0h Protect=%0b",
												(rw.kind == UVM_WRITE) ? "Write" : "Read", 
												item.addr, item.data, item.pstrb, item.pprot), UVM_HIGH)
		return item;
	endfunction : reg2bus
//Bus2reg: Adapter -> Predictor
	virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
		apb_seq_item 	item;

		if (!$cast(item, bus_item)) begin
			`uvm_fatal(get_type_name(), "[ADAPTER - Bus2Reg | Failed]")
			return ;
		end
	  //---------------------------------------------------------------------
		rw.kind		=	(item.pwrite == APB_WRITE) ? UVM_WRITE : UVM_READ;
		rw.addr		=	item.addr;
		rw.data		=	item.data;
		rw.status 	= 	(item.pslverr) ? UVM_NOT_OK : UVM_IS_OK;

		`uvm_info(get_type_name(), $sformatf("[ADAPTER - Bus2Reg] %s | Addr=0x%08h Data=0x%08h | Status=%s",
											((item.pwrite == APB_WRITE) ? "WRITE" : "READ"), 
												rw.addr, rw.data, rw.status.name()), UVM_HIGH)
	endfunction : bus2reg
endclass : apb_reg_adapter
`endif
