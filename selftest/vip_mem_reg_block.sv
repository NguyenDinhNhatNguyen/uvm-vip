// Four registers on the first words of apb_mem_slave, enough to run the adapter through uvm_reg.
class vip_mem_reg_block extends uvm_reg_block;
  `uvm_object_utils(vip_mem_reg_block)
  rand vip_mem_reg r[4];
  function new(string name = "vip_mem_reg_block");
    super.new(name, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
    foreach (r[i]) begin
      r[i] = vip_mem_reg::type_id::create($sformatf("r%0d", i));
      r[i].configure(this);
      r[i].build();
      default_map.add_reg(r[i], i * 4, "RW");
    end
    lock_model();
  endfunction
endclass
