library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity status_reg is
    port (
        clk    : in  std_logic;
        reset  : in  std_logic;
        ce     : in  std_logic;
        i      : in  std_logic_vector(3 downto 0);  -- Z, N, C, V
        o      : out std_logic_vector(3 downto 0)
    );
end status_reg;

architecture rtl of status_reg is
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
