library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity instr_reg is
    port (
        clk    : in  std_logic;
        reset  : in  std_logic;
        ce     : in  std_logic;
        i      : in  std_logic_vector(15 downto 0);
        o      : out std_logic_vector(15 downto 0)
    );
end instr_reg;

architecture rtl of instr_reg is
begin
    process(clk, reset)
    begin
        if reset = '1' then
            o <= (others => '0');
        elsif rising_edge(clk) then
            if ce = '1' then
                o <= i;
            end if;
        end if;
    end process;
end rtl;
