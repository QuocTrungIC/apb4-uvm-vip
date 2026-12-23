`ifndef APB_REG_BLOCK_SV
`define APB_REG_BLOCK_SV
//Fields (parent | size | lsb_pos | access | volatile | reset | has_reset | is_rand | individually_accessible)
//CTRL - 0x000
class apb_ctrl_reg extends uvm_reg;
	`uvm_object_utils(apb_ctrl_reg)

	rand uvm_reg_field 	tz_en;
	uvm_reg_field 		rsvd;
//Constructor
	function new (string name ="apb_ctrl_reg");
		super.new(name, 32, UVM_NO_COVERAGE);
	endfunction : new
//Build
	virtual function void build();
		tz_en 	= uvm_reg_field::type_id::create("tz_en");
		rsvd 	= uvm_reg_field::type_id::create("rsvd");

		tz_en.configure	(this, 1, 0, "RW", 0, 1'h1, 1, 1, 0);
		rsvd.configure	(this, 31, 1, "RO", 0, 31'h0, 1, 0, 0);

		add_hdl_path_slice("tz_en", 0, 1);
	endfunction : build
endclass : apb_ctrl_reg

//SEC_BASE - 0x004
class apb_sec_base_reg extends uvm_reg;
	`uvm_object_utils(apb_sec_base_reg)

		 uvm_reg_field rsvd_lo;
	rand uvm_reg_field base;
		 uvm_reg_field rsvd_hi;
//Constructor
	function new (string name ="apb_sec_base_reg");
		super.new(name, 32, UVM_NO_COVERAGE);
	endfunction : new
//Build
	virtual function void build();
		rsvd_lo = uvm_reg_field::type_id::create("rsvd_lo");
		base	= uvm_reg_field::type_id::create("base");
		rsvd_hi = uvm_reg_field::type_id::create("rsvd_hi");

		rsvd_lo.configure(this, 2, 0, "RO", 0, 2'd0, 1, 0, 0);
		base.configure	 (this, 8, 2, "RW", 0, 8'h80, 1, 1, 0);
		rsvd_hi.configure(this, 22, 10, "RO", 0, 22'd0, 1, 0, 0);

		add_hdl_path_slice("sec_base_q", 2, 8);
	endfunction : build
endclass : apb_sec_base_reg

//ERR_STAT - 0x008
class apb_err_stat_reg extends uvm_reg;
	`uvm_object_utils(apb_err_stat_reg)

	rand uvm_reg_field sec_err;
		 uvm_reg_field rsvd;
//Constructor
	function new (string name ="apb_err_stat_reg");
		super.new(name, 32, UVM_NO_COVERAGE);
	endfunction : new
//Build
	virtual function void build();
		sec_err = uvm_reg_field::type_id::create("sec_err");
		rsvd 	= uvm_reg_field::type_id::create("rsvd");

		sec_err.configure(this, 1, 0, "W1C", 1, 1'b0, 1, 1, 0);
		rsvd.configure(this, 31, 1, "RO", 0, 31'h0, 1, 0, 0);

		add_hdl_path_slice("sec_err", 0, 1);
	endfunction : build
endclass : apb_err_stat_reg

//ERR_ADDR - 0x00C
class apb_err_addr_reg extends uvm_reg;
	`uvm_object_utils(apb_err_addr_reg)

	uvm_reg_field err_addr;
//Constructor
	function new (string name ="apb_err_addr_reg");
		super.new(name, 32, UVM_NO_COVERAGE);
	endfunction : new
//Build
	virtual function void build();
		err_addr = uvm_reg_field::type_id::create("err_addr");

		err_addr.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);

		add_hdl_path_slice("err_addr", 0, 32);
	endfunction : build
endclass : apb_err_addr_reg

//Reg_block - Map
class apb_reg_block extends uvm_reg_block;
	`uvm_object_utils(apb_reg_block)

	rand apb_ctrl_reg ctrl;
	rand apb_sec_base_reg sec_base;
	rand apb_err_stat_reg err_stat;
	rand apb_err_addr_reg err_addr;
//Constructor
	function new (string name ="apb_reg_block");
		super.new(name, UVM_NO_COVERAGE);
	endfunction : new
//Build
	virtual function void build();
		default_map = create_map("default_map", 32'h0000_0000, 4, UVM_LITTLE_ENDIAN);
	//Ctrl
		ctrl = apb_ctrl_reg::type_id::create("ctrl");
		ctrl.configure(this, null, "");
		ctrl.build();
		default_map.add_reg(ctrl, 32'h0000_0000, "RW");
	//Sec-Base
		sec_base = apb_sec_base_reg::type_id::create("sec_base");
		sec_base.configure(this, null, "");
		sec_base.build();
		default_map.add_reg(sec_base, 32'h0000_0004, "RW");
	//Err_Stat
		err_stat = apb_err_stat_reg::type_id::create("err_stat");
		err_stat.configure(this, null, "");
		err_stat.build();
		default_map.add_reg(err_stat, 32'h0000_0008, "RW");
	//Err_Addr
		err_addr = apb_err_addr_reg::type_id::create("err_addr");
		err_addr.configure(this, null , "");
		err_addr.build();
		default_map.add_reg(err_addr, 32'h0000_000C, "RO");

	//Lock RAL
		add_hdl_path("tb_top.dut", "RTL");
		lock_model();
	endfunction : build
endclass : apb_reg_block
`endif
