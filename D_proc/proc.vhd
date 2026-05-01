-------------------------------------------------------------------------------
-- Top-level processor component
--
-- Ports:
--   - clk [in]  : clock signal
--   - rst [in]  : reset signal
--
--   - ram_addr [out] : memory address
--   - ram_din  [out] : data input to memory
--   - ram_dout [in]  : data output from memory
--   - ram_we   [out] : write enable signal for memory
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity proc is
  port ( clk : in  std_logic;
         rst : in  std_logic;
         
         ram_addr : out std_logic_vector(15 downto 0);
         ram_din  : out std_logic_vector(15 downto 0);
         ram_dout : in  std_logic_vector(15 downto 0);
         ram_we   : out std_logic );
end entity;

architecture arch of proc is

  -- -----------------------------------------------------------------------
  -- Sub-component declarations
  -- -----------------------------------------------------------------------

  component instr_reg is
    port ( clk : in  std_logic;
           ce  : in  std_logic;
           rst : in  std_logic;

           instr : in  std_logic_vector(15 downto 0);
           cond  : out std_logic_vector(3 downto 0);
           op    : out std_logic_vector(3 downto 0);
           updt  : out std_logic;
           imm   : out std_logic;
           val   : out std_logic_vector(5 downto 0) );
  end component;

  component status_reg is
    port ( clk : in  std_logic;
           ce  : in  std_logic;
           rst : in  std_logic;

           i : in  std_logic_vector(3 downto 0);
           o : out std_logic_vector(3 downto 0) );
  end component;

  component reg_file is
    port ( clk : in  std_logic;
           rst : in  std_logic;

           acc_out : out std_logic_vector(15 downto 0);
           acc_ce  : in  std_logic;

           pc_out : out std_logic_vector(15 downto 0);
           pc_ce  : in  std_logic;
           rpc_ce : in  std_logic;

           rx_num : in  std_logic_vector(5 downto 0);
           rx_out : out std_logic_vector(15 downto 0);
           rx_ce  : in  std_logic;

           din : in  std_logic_vector(15 downto 0) );
  end component;

  component alu is
    port ( op : in  std_logic_vector(3 downto 0);
           i1 : in  std_logic_vector(15 downto 0);
           i2 : in  std_logic_vector(15 downto 0);
           o  : out std_logic_vector(15 downto 0);
           st : out std_logic_vector(3 downto 0) );
  end component;

  component control is
    port ( clk : in  std_logic;
           rst : in  std_logic;

           status     : in  std_logic_vector(3 downto 0);
           instr_cond : in  std_logic_vector(3 downto 0);
           instr_op   : in  std_logic_vector(3 downto 0);
           instr_updt : in  std_logic;

           instr_ce  : out std_logic;
           status_ce : out std_logic;
           acc_ce    : out std_logic;
           pc_ce     : out std_logic;
           rpc_ce    : out std_logic;
           rx_ce     : out std_logic;

           ram_we : out std_logic;

           sel_ram_addr : out std_logic;
           sel_op1      : out std_logic;
           sel_rf_din   : out std_logic_vector(1 downto 0) );
  end component;

  -- -----------------------------------------------------------------------
  -- Internal signals
  -- -----------------------------------------------------------------------

  -- Decoded instruction fields
  signal instr_cond : std_logic_vector(3 downto 0);
  signal instr_op   : std_logic_vector(3 downto 0);
  signal instr_updt : std_logic;
  signal instr_imm  : std_logic;
  signal instr_val  : std_logic_vector(5 downto 0);

  -- Status register output
  signal status : std_logic_vector(3 downto 0);

  -- Register file outputs
  signal acc_out : std_logic_vector(15 downto 0);
  signal pc_out  : std_logic_vector(15 downto 0);
  signal rx_out  : std_logic_vector(15 downto 0);

  -- ALU outputs
  signal alu_o  : std_logic_vector(15 downto 0);
  signal alu_st : std_logic_vector(3 downto 0);

  -- Control signals
  signal ctrl_instr_ce     : std_logic;
  signal ctrl_status_ce    : std_logic;
  signal ctrl_acc_ce       : std_logic;
  signal ctrl_pc_ce        : std_logic;
  signal ctrl_rpc_ce       : std_logic;
  signal ctrl_rx_ce        : std_logic;
  signal ctrl_sel_ram_addr : std_logic;
  signal ctrl_sel_op1      : std_logic;
  signal ctrl_sel_rf_din   : std_logic_vector(1 downto 0);

  -- Pipeline registers: op1, op2 (sampled at decode), res (sampled at exec)
  signal op1_r : std_logic_vector(15 downto 0);
  signal op2_r : std_logic_vector(15 downto 0);
  signal res_r : std_logic_vector(15 downto 0);

  -- Register file data input mux output
  signal rf_din : std_logic_vector(15 downto 0);

begin

  -- -----------------------------------------------------------------------
  -- Sub-component instantiations
  -- -----------------------------------------------------------------------

  u_instr_reg : instr_reg
    port map ( clk   => clk,
               ce    => ctrl_instr_ce,
               rst   => rst,
               instr => ram_dout,
               cond  => instr_cond,
               op    => instr_op,
               updt  => instr_updt,
               imm   => instr_imm,
               val   => instr_val );

  u_status_reg : status_reg
    port map ( clk => clk,
               ce  => ctrl_status_ce,
               rst => rst,
               i   => alu_st,
               o   => status );

  u_reg_file : reg_file
    port map ( clk     => clk,
               rst     => rst,
               acc_out => acc_out,
               acc_ce  => ctrl_acc_ce,
               pc_out  => pc_out,
               pc_ce   => ctrl_pc_ce,
               rpc_ce  => ctrl_rpc_ce,
               rx_num  => instr_val,
               rx_out  => rx_out,
               rx_ce   => ctrl_rx_ce,
               din     => rf_din );

  u_alu : alu
    port map ( op => instr_op,
               i1 => op1_r,
               i2 => op2_r,
               o  => alu_o,
               st => alu_st );

  u_control : control
    port map ( clk          => clk,
               rst          => rst,
               status       => status,
               instr_cond   => instr_cond,
               instr_op     => instr_op,
               instr_updt   => instr_updt,
               instr_ce     => ctrl_instr_ce,
               status_ce    => ctrl_status_ce,
               acc_ce       => ctrl_acc_ce,
               pc_ce        => ctrl_pc_ce,
               rpc_ce       => ctrl_rpc_ce,
               rx_ce        => ctrl_rx_ce,
               ram_we       => ram_we,
               sel_ram_addr => ctrl_sel_ram_addr,
               sel_op1      => ctrl_sel_op1,
               sel_rf_din   => ctrl_sel_rf_din );

  -- -----------------------------------------------------------------------
  -- Pipeline register: op1  (always clocked; reset to 0)
  -- Mux: sel_op1='0' -> acc_out, sel_op1='1' -> pc_out
  -- -----------------------------------------------------------------------
  process(clk, rst)
  begin
    if rst = '1' then
      op1_r <= (others => '0');
    elsif clk'event and clk = '1' then
      if ctrl_sel_op1 = '0' then
        op1_r <= acc_out;
      else
        op1_r <= pc_out;
      end if;
    end if;
  end process;

  -- -----------------------------------------------------------------------
  -- Pipeline register: op2  (always clocked; reset to 0)
  -- Mux: imm='0' -> rx_out, imm='1' -> zero-extended val
  -- -----------------------------------------------------------------------
  process(clk, rst)
  begin
    if rst = '1' then
      op2_r <= (others => '0');
    elsif clk'event and clk = '1' then
      if instr_imm = '0' then
        op2_r <= rx_out;
      else
        op2_r <= "0000000000" & instr_val;
      end if;
    end if;
  end process;

  -- -----------------------------------------------------------------------
  -- Pipeline register: res  (always clocked; reset to 0)
  -- -----------------------------------------------------------------------
  process(clk, rst)
  begin
    if rst = '1' then
      res_r <= (others => '0');
    elsif clk'event and clk = '1' then
      res_r <= alu_o;
    end if;
  end process;

  -- -----------------------------------------------------------------------
  -- Register file input mux
  -- sel_rf_din = "00" -> res_r (ALU result)
  --              "01" -> ram_dout (memory read)
  --              "10" -> pc_out + 1 (incremented PC)
  -- -----------------------------------------------------------------------
  rf_din <= res_r          when ctrl_sel_rf_din = "00" else
            ram_dout       when ctrl_sel_rf_din = "01" else
            pc_out + 1;   -- "10": incremented PC

  -- -----------------------------------------------------------------------
  -- RAM address mux
  -- sel_ram_addr='0' -> pc_out (instruction fetch)
  -- sel_ram_addr='1' -> op2_r  (data access)
  -- -----------------------------------------------------------------------
  ram_addr <= pc_out when ctrl_sel_ram_addr = '0' else op2_r;

  -- -----------------------------------------------------------------------
  -- RAM data input: always the accumulator value (for STA)
  -- -----------------------------------------------------------------------
  ram_din <= acc_out;

end architecture;

