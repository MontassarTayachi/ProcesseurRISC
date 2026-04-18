library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity register_bank is
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        -- Write port
        din      : in  std_logic_vector(15 downto 0);
        acc_ce   : in  std_logic;  -- clock enable for R0 (accumulator)
        pc_ce    : in  std_logic;  -- clock enable for R63 (PC)
        rpc_ce   : in  std_logic;  -- clock enable for R62 (RPC)
        rx_ce    : in  std_logic;  -- clock enable for register selected by rx_num
        -- Read port
        rx_num   : in  std_logic_vector(5 downto 0);  -- register select
        rx_out   : out std_logic_vector(15 downto 0);  -- selected register output
        -- Direct outputs
        acc_out  : out std_logic_vector(15 downto 0);  -- R0
        pc_out   : out std_logic_vector(15 downto 0)   -- R63
    );
end register_bank;

architecture rtl of register_bank is
    type reg_array_t is array (0 to 63) of std_logic_vector(15 downto 0);
    signal regs : reg_array_t;
begin

    -- Asynchronous read
    rx_out  <= regs(to_integer(unsigned(rx_num)));
    acc_out <= regs(0);
    pc_out  <= regs(63);

    -- Synchronous write
    process(clk, reset)
    begin
        if reset = '1' then
            for i in 0 to 63 loop
                regs(i) <= (others => '0');
            end loop;
        elsif rising_edge(clk) then
            if acc_ce = '1' then
                regs(0) <= din;
            end if;
            if pc_ce = '1' then
                regs(63) <= din;
            end if;
            if rpc_ce = '1' then
                regs(62) <= din;
            end if;
            if rx_ce = '1' then
                regs(to_integer(unsigned(rx_num))) <= din;
            end if;
        end if;
    end process;

end rtl;
