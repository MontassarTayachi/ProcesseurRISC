library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_register_bank is
end tb_register_bank;

architecture sim of tb_register_bank is
    signal clk, reset : std_logic := '0';
    signal din        : std_logic_vector(15 downto 0) := (others => '0');
    signal acc_ce, pc_ce, rpc_ce, rx_ce : std_logic := '0';
    signal rx_num     : std_logic_vector(5 downto 0) := (others => '0');
    signal rx_out, acc_out, pc_out : std_logic_vector(15 downto 0);

    constant CLK_PERIOD : time := 10 ns;
begin

    clk <= not clk after CLK_PERIOD / 2;

    uut: entity work.register_bank
        port map (
            clk => clk, reset => reset,
            din => din, acc_ce => acc_ce, pc_ce => pc_ce,
            rpc_ce => rpc_ce, rx_ce => rx_ce,
            rx_num => rx_num, rx_out => rx_out,
            acc_out => acc_out, pc_out => pc_out
        );

    stim: process
    begin
        reset <= '1'; wait for CLK_PERIOD * 2;
        reset <= '0';

        -- Write to acc (R0)
        din <= x"ABCD"; acc_ce <= '1';
        wait for CLK_PERIOD;
        acc_ce <= '0';
        assert acc_out = x"ABCD" report "Acc write failed" severity error;

        -- Write to R5 via rx
        din <= x"1234"; rx_num <= "000101"; rx_ce <= '1';
        wait for CLK_PERIOD;
        rx_ce <= '0';
        assert rx_out = x"1234" report "Rx write failed" severity error;

        -- Write to PC (R63)
        din <= x"0010"; pc_ce <= '1';
        wait for CLK_PERIOD;
        pc_ce <= '0';
        assert pc_out = x"0010" report "PC write failed" severity error;

        report "Register bank testbench completed" severity note;
        wait;
    end process;

end sim;
