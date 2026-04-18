library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_processeur is
end tb_processeur;

architecture sim of tb_processeur is

    signal clk       : std_logic := '0';
    signal reset     : std_logic := '1';
    signal state_out : std_logic_vector(2 downto 0);
    signal acc_dbg   : std_logic_vector(15 downto 0);
    signal pc_dbg    : std_logic_vector(15 downto 0);

    constant CLK_PERIOD : time := 10 ns;

begin

    -- Clock generation
    clk <= not clk after CLK_PERIOD / 2;

    -- DUT
    uut: entity work.processeur
        port map (
            clk       => clk,
            reset     => reset,
            state_out => state_out,
            acc_dbg   => acc_dbg,
            pc_dbg    => pc_dbg
        );

    -- Stimulus: load program into RAM via shared signal
    -- Program:
    --   @0: MTAT 0x05      -> Acc = 5            (cond=0001, op=1000, updt=0, imm=1, val=000101) = 0x1845
    --   @1: ADDTS 0x03     -> Acc = Acc + 3 = 8   (cond=0001, op=0100, updt=1, imm=1, val=000011) = 0x14C3
    --   @2: SUBTS 0x02     -> Acc = Acc - 2 = 6   (cond=0001, op=0101, updt=1, imm=1, val=000010) = 0x15C2
    --   @3: STPT            -> Halt                (cond=0001, op=1111, updt=0, imm=0, val=000000) = 0x1F00

    -- Encoding: cond(4) | op(4) | updt(1) | imm(1) | val(6)
    -- MTAT 5:   0001_1000_0_1_000101 = 0001 1000 0100 0101 = 0x1845
    -- ADDTS 3:  0001_0100_1_1_000011 = 0001 0100 1100 0011 = 0x14C3
    -- SUBTS 2:  0001_0101_1_1_000010 = 0001 0101 1100 0010 = 0x15C2
    -- STPT:     0001_1111_0_0_000000 = 0001 1111 0000 0000 = 0x1F00

    -- Load program into RAM using force (ModelSim) or initial values
    -- We'll initialize RAM inside processeur entity for test

    stim_proc: process
    begin
        -- Reset
        reset <= '1';
        wait for CLK_PERIOD * 2;
        reset <= '0';

        -- Wait for program execution (4 instructions x 5 cycles = 20 cycles + margin)
        wait for CLK_PERIOD * 30;

        -- Check results
        assert acc_dbg = x"0006"
            report "ERROR: Acc should be 6, got " & integer'image(to_integer(unsigned(acc_dbg)))
            severity error;

        assert pc_dbg = x"0003"
            report "ERROR: PC should be 3"
            severity error;

        report "Simulation completed successfully" severity note;
        wait;
    end process;

end sim;
