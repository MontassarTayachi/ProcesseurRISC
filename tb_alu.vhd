library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_alu is
end tb_alu;

architecture sim of tb_alu is
    signal op     : std_logic_vector(3 downto 0);
    signal a, b   : std_logic_vector(15 downto 0);
    signal result : std_logic_vector(15 downto 0);
    signal flags  : std_logic_vector(3 downto 0);
begin

    uut: entity work.alu
        port map (op => op, a => a, b => b, result => result, flags => flags);

    stim: process
    begin
        -- AND
        op <= "0000"; a <= x"FF0F"; b <= x"0FF0";
        wait for 10 ns;
        assert result = x"0F00" report "AND failed" severity error;

        -- OR
        op <= "0001"; a <= x"FF00"; b <= x"00FF";
        wait for 10 ns;
        assert result = x"FFFF" report "OR failed" severity error;

        -- ADD
        op <= "0100"; a <= x"0005"; b <= x"0003";
        wait for 10 ns;
        assert result = x"0008" report "ADD failed" severity error;

        -- SUB
        op <= "0101"; a <= x"000A"; b <= x"0003";
        wait for 10 ns;
        assert result = x"0007" report "SUB failed" severity error;

        -- ADD overflow
        op <= "0100"; a <= x"7FFF"; b <= x"0001";
        wait for 10 ns;
        assert result = x"8000" report "ADD overflow result failed" severity error;
        assert flags(0) = '1' report "ADD overflow flag failed" severity error;

        -- NOT
        op <= "0011"; a <= x"00FF"; b <= x"0000";
        wait for 10 ns;
        assert result = x"FF00" report "NOT failed" severity error;

        -- LSL by 1
        op <= "0110"; a <= x"0001"; b <= x"0001";
        wait for 10 ns;
        assert result = x"0002" report "LSL failed" severity error;

        -- MTA
        op <= "1000"; a <= x"0000"; b <= x"1234";
        wait for 10 ns;
        assert result = x"1234" report "MTA failed" severity error;

        report "ALU testbench completed" severity note;
        wait;
    end process;

end sim;
