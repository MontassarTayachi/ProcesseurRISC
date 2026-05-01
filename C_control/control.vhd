-------------------------------------------------------------------------------
-- Control unit
--
-- Ports:
--   - clk [in]  : clock signal
--   - rst [in]  : reset signal
--
--   - status     [in]  : status flags
--   - instr_cond [in]  : instruction condition
--   - instr_op   [in]  : instruction opcode
--   - instr_updt [in]  : instruction update flag
--
--   - instr_ce  [out] : clock enable signal for instruction register
--   - status_ce [out] : clock enable signal for status register
--   - acc_ce    [out] : clock enable signal for accumulator
--   - pc_ce     [out] : clock enable signal for program counter
--   - rpc_ce    [out] : clock enable signal for return program counter
--   - rx_ce     [out] : clock enable signal for register
--
--   - ram_we [out] : write enable signal for memory
--
--   - sel_ram_addr [out] : memory address selection:
--                            - 0 for program counter
--                            - 1 for operand 2 (Rx/x)
--   - sel_op1      [out] : operand 1 selection:
--                            - 0 for accumulator
--                            - 1 for program counter
--   - sel_rf_din   [out] : register file input selection:
--                            - 00 for ALU result
--                            - 01 for memory output
--                            - 10 for incremented program counter
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;

entity control is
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
end entity;

architecture arch of control is
  type state is (st_fetch1, st_fetch2, st_decode, st_exec, st_store);

  signal state_0 : state;
  signal state_r : state := st_fetch1;

  -- Condition evaluation: '1' if the instruction should execute
  signal cond_ok : std_logic;

begin

  state_0 <= st_fetch2 when state_r = st_fetch1 else
             st_decode when state_r = st_fetch2 else
             st_exec   when state_r = st_decode else
             st_store  when state_r = st_exec   else
             st_fetch1 when state_r = st_store  else
             state_r;

  process(clk, rst)
  begin
    if rst = '1' then
      state_r <= st_fetch1;
    elsif clk'event and clk = '1' then
      state_r <= state_0;
    end if;
  end process;

  -- -----------------------------------------------------------------
  -- Condition evaluation
  -- -----------------------------------------------------------------
  cond_ok <= '0'                               when instr_cond = "0000" else  -- F
             '1'                               when instr_cond = "0001" else  -- T
             status(3)                         when instr_cond = "0010" else  -- Z
             not status(3)                     when instr_cond = "0011" else  -- NZ
             (not status(3) and not status(2)) when instr_cond = "0100" else  -- P
             (status(3) or status(2))          when instr_cond = "0101" else  -- NP
             status(2)                         when instr_cond = "0110" else  -- N
             not status(2)                     when instr_cond = "0111" else  -- NN
             status(1)                         when instr_cond = "1000" else  -- C
             not status(1)                     when instr_cond = "1001" else  -- NC
             status(0)                         when instr_cond = "1010" else  -- V
             not status(0)                     when instr_cond = "1011" else  -- NV
             '0';

  -- -----------------------------------------------------------------
  -- Control signal generation
  -- -----------------------------------------------------------------
  process(state_r, cond_ok, instr_op, instr_updt)
  begin
    -- Default: all signals inactive
    instr_ce     <= '0';
    status_ce    <= '0';
    acc_ce       <= '0';
    pc_ce        <= '0';
    rpc_ce       <= '0';
    rx_ce        <= '0';
    ram_we       <= '0';
    sel_ram_addr <= '0';
    sel_op1      <= '0';
    sel_rf_din   <= "00";

    case state_r is

      -- ---------------------------------------------------------------
      -- FETCH 1: put PC on address bus (sel_ram_addr='0' by default)
      -- ---------------------------------------------------------------
      when st_fetch1 =>
        sel_ram_addr <= '0';

      -- ---------------------------------------------------------------
      -- FETCH 2: clock instruction into instruction register
      -- ---------------------------------------------------------------
      when st_fetch2 =>
        instr_ce <= '1';

      -- ---------------------------------------------------------------
      -- DECODE: set up operand 1 mux
      -- ---------------------------------------------------------------
      when st_decode =>
        if instr_op = "1100" or instr_op = "1101" then  -- JRP, JRN: op1 = PC
          sel_op1 <= '1';
        end if;

      -- ---------------------------------------------------------------
      -- EXEC
      -- ---------------------------------------------------------------
      when st_exec =>
        if cond_ok = '0' then
          -- Condition not met: only advance PC
          pc_ce      <= '1';
          sel_rf_din <= "10";

        elsif instr_op = "1000" then           -- LDA
          pc_ce        <= '1';
          sel_ram_addr <= '1';
          sel_rf_din   <= "10";

        elsif instr_op = "1001" then           -- STA
          pc_ce        <= '1';
          sel_ram_addr <= '1';
          ram_we       <= '1';
          sel_rf_din   <= "10";

        elsif instr_op = "1111" then           -- CAL: save PC+1 to RPC
          rpc_ce     <= '1';
          sel_rf_din <= "10";

        elsif instr_op = "1100" or instr_op = "1101" or
              instr_op = "1110" then            -- JRP, JRN, JPR: PC updated at store
          null;

        else                                   -- ALU operations (0-7, 10-11)
          if instr_updt = '1' then
            status_ce <= '1';
          end if;
          pc_ce      <= '1';
          sel_rf_din <= "10";
        end if;

      -- ---------------------------------------------------------------
      -- STORE
      -- ---------------------------------------------------------------
      when st_store =>
        if cond_ok = '0' then
          null;  -- condition not met: nothing to store

        elsif instr_op = "1100" or instr_op = "1101" or
              instr_op = "1110" or instr_op = "1111" then  -- JRP,JRN,JPR,CAL
          pc_ce      <= '1';
          sel_rf_din <= "00";                 -- PC <- ALU result

        elsif instr_op = "1011" then           -- MTR: rX <- Acc
          rx_ce      <= '1';
          sel_rf_din <= "00";

        elsif instr_op = "1001" then           -- STA: nothing to write back
          null;

        elsif instr_op = "1000" then           -- LDA: Acc <- mem[rX]
          acc_ce     <= '1';
          sel_rf_din <= "01";

        else                                   -- ALU result -> Acc
          acc_ce     <= '1';
          sel_rf_din <= "00";
        end if;

    end case;
  end process;

end architecture;
