library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity control_unit is
    port (
        clk           : in  std_logic;
        reset         : in  std_logic;
        -- Instruction fields
        instr         : in  std_logic_vector(15 downto 0);
        -- Status flags (Z, N, C, V)
        status        : in  std_logic_vector(3 downto 0);
        -- Control signals
        instr_ce      : out std_logic;
        status_ce     : out std_logic;
        acc_ce        : out std_logic;
        pc_ce         : out std_logic;
        rpc_ce        : out std_logic;
        rx_ce         : out std_logic;
        ram_we        : out std_logic;
        sel_ram_addr  : out std_logic;  -- 0: PC, 1: ALU result
        sel_op1       : out std_logic;  -- 0: acc, 1: PC
        sel_rf_din    : out std_logic;  -- 0: ALU result, 1: RAM data
        -- State output (for debug)
        state_out     : out std_logic_vector(2 downto 0)
    );
end control_unit;

architecture rtl of control_unit is
    type state_t is (FETCH1, FETCH2, DECODE, EXEC, STORE);
    signal state_r, state_next : state_t;

    -- Instruction fields
    alias cond_field : std_logic_vector(3 downto 0) is instr(15 downto 12);
    alias op_field   : std_logic_vector(3 downto 0) is instr(11 downto 8);
    alias updt_field : std_logic is instr(7);
    alias imm_field  : std_logic is instr(6);

    signal cond_ok : std_logic;
begin

    -- Condition evaluation
    process(cond_field, status)
        variable z, n, c, v : std_logic;
    begin
        z := status(3);
        n := status(2);
        c := status(1);
        v := status(0);

        case cond_field is
            when "0001" => cond_ok <= '1';          -- T (True, always)
            when "0010" => cond_ok <= z;             -- Z
            when "0011" => cond_ok <= not z;         -- NZ
            when "0100" => cond_ok <= (not z) and (not n); -- P (positive)
            when "0101" => cond_ok <= n;             -- N (negative)
            when "0110" => cond_ok <= c;             -- C
            when "0111" => cond_ok <= not c;         -- NC
            when "1000" => cond_ok <= v;             -- V
            when "1001" => cond_ok <= not v;         -- NV
            when others => cond_ok <= '0';           -- F (false/never)
        end case;
    end process;

    -- FSM state register
    process(clk, reset)
    begin
        if reset = '1' then
            state_r <= FETCH1;
        elsif rising_edge(clk) then
            state_r <= state_next;
        end if;
    end process;

    -- FSM next state (always cycles through 5 states)
    process(state_r, op_field, cond_ok)
    begin
        case state_r is
            when FETCH1 => state_next <= FETCH2;
            when FETCH2 => state_next <= DECODE;
            when DECODE => state_next <= EXEC;
            when EXEC   => state_next <= STORE;
            when STORE  =>
                -- If STP and condition met, stay in STORE (halt)
                if op_field = "1111" and cond_ok = '1' then
                    state_next <= STORE;
                else
                    state_next <= FETCH1;
                end if;
            when others  => state_next <= FETCH1;
        end case;
    end process;

    -- Control signal generation
    process(state_r, op_field, updt_field, imm_field, cond_ok)
    begin
        -- Default all signals inactive
        instr_ce     <= '0';
        status_ce    <= '0';
        acc_ce       <= '0';
        pc_ce        <= '0';
        rpc_ce       <= '0';
        rx_ce        <= '0';
        ram_we       <= '0';
        sel_ram_addr <= '0';
        sel_op1      <= '0';
        sel_rf_din   <= '0';

        case state_r is
            when FETCH1 =>
                -- Put PC on address bus
                sel_ram_addr <= '0';  -- select PC for RAM address

            when FETCH2 =>
                -- Store instruction word from RAM into instruction register
                instr_ce <= '1';

            when DECODE =>
                -- Operands are latched; nothing special to drive here
                null;

            when EXEC =>
                -- ALU computes; also increment PC
                -- PC = PC + 1 always (except CAL overrides in STORE)
                sel_op1 <= '0';  -- acc as op1 by default

                -- RAM access for LDR/STR
                if cond_ok = '1' then
                    if op_field = "1011" then  -- LDR
                        sel_ram_addr <= '1';   -- ALU result (address) on RAM addr bus
                    elsif op_field = "1100" then  -- STR
                        sel_ram_addr <= '1';
                        ram_we <= '1';
                    end if;
                end if;

                -- PC increment: PC = PC + 1
                pc_ce <= '1';

                -- For CAL: save return address in RPC
                if cond_ok = '1' and op_field = "1101" then
                    rpc_ce <= '1';
                end if;

                -- Update status flags if updt = 1 and condition met
                if updt_field = '1' and cond_ok = '1' then
                    status_ce <= '1';
                end if;

            when STORE =>
                if cond_ok = '1' then
                    case op_field is
                        -- Arithmetic/Logic: result -> acc
                        when "0000" | "0001" | "0010" | "0011" |
                             "0100" | "0101" | "0110" | "0111" =>
                            acc_ce <= '1';
                            sel_rf_din <= '0';  -- ALU result

                        -- MTA: result -> acc
                        when "1000" =>
                            acc_ce <= '1';
                            sel_rf_din <= '0';

                        -- MTR: result -> rx
                        when "1001" =>
                            rx_ce <= '1';
                            sel_rf_din <= '0';

                        -- MFA: acc -> rx
                        when "1010" =>
                            rx_ce <= '1';
                            sel_rf_din <= '0';

                        -- LDR: RAM data -> acc
                        when "1011" =>
                            acc_ce <= '1';
                            sel_rf_din <= '1';  -- RAM data
                            sel_ram_addr <= '1';

                        -- STR: nothing to store in register
                        when "1100" =>
                            null;

                        -- CAL: target address -> PC
                        when "1101" =>
                            pc_ce <= '1';
                            sel_rf_din <= '0';

                        -- RET: RPC -> PC
                        when "1110" =>
                            pc_ce <= '1';
                            sel_rf_din <= '0';

                        -- STP: halt
                        when "1111" =>
                            null;

                        when others =>
                            null;
                    end case;
                end if;

            when others =>
                null;
        end case;
    end process;

    -- State output for debug
    with state_r select state_out <=
        "000" when FETCH1,
        "001" when FETCH2,
        "010" when DECODE,
        "011" when EXEC,
        "100" when STORE,
        "000" when others;

end rtl;
