-------------------------------------------------------------------------------
-- Arithmetic logic unit
--
-- Ports:
--   - op [in]  : 4-bit instruction opcode
--   - i1 [in]  : operand 1
--   - i2 [in]  : operand 2
--   - o  [out] : result
--   - st [out] : 4-bit status flags
-------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_unsigned.all;

entity alu is
  port ( op : in  std_logic_vector(3 downto 0);
         i1 : in  std_logic_vector(15 downto 0);
         i2 : in  std_logic_vector(15 downto 0);
         o  : out std_logic_vector(15 downto 0);
         st : out std_logic_vector(3 downto 0) );
end entity;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

architecture arch of alu is
begin
  process(op, i1, i2)
    variable res   : std_logic_vector(15 downto 0);
    variable res17 : unsigned(16 downto 0);
    variable z, n, c, v : std_logic;
    variable amt   : integer;
    variable go_left : boolean;
  begin
    res := (others => '0');
    z := '0'; n := '0'; c := '0'; v := '0';

    case op is

      -- ---------------------------------------------------------------
      -- Logical operations (update Z, N only; C=0, V=0)
      -- ---------------------------------------------------------------
      when "0000" =>                         -- AND
        res := i1 and i2;

      when "0001" =>                         -- OR
        res := i1 or i2;

      when "0010" =>                         -- XOR
        res := i1 xor i2;

      when "0011" =>                         -- NOT  (uses i2)
        res := not i2;

      -- ---------------------------------------------------------------
      -- Arithmetic operations
      -- ---------------------------------------------------------------
      when "0100" =>                         -- ADD
        res17 := ('0' & unsigned(i1)) + ('0' & unsigned(i2));
        res   := std_logic_vector(res17(15 downto 0));
        c     := res17(16);
        v     := (not i1(15) and not i2(15) and res(15)) or
                 (    i1(15) and     i2(15) and not res(15));

      when "0101" =>                         -- SUB  (i1 - i2)
        -- Use i1 + NOT(i2) + 1; carry=1 means no borrow (i1 >= i2 unsigned)
        res17 := ('0' & unsigned(i1)) + ('0' & unsigned(not i2)) + 1;
        res   := std_logic_vector(res17(15 downto 0));
        c     := res17(16);
        v     := (not i1(15) and     i2(15) and     res(15)) or
                 (    i1(15) and not i2(15) and not res(15));

      -- ---------------------------------------------------------------
      -- Shift operations
      -- LSL: left when i2>=0, right when i2<0
      -- LSR: right when i2>=0, left when i2<0
      -- C = 1 if any bit ejected from the HIGH (MSB) side
      -- V = 1 if sign changes
      -- ---------------------------------------------------------------
      when "0110" | "0111" =>                -- LSL | LSR
        go_left := (op = "0110" and i2(15) = '0') or
                   (op = "0111" and i2(15) = '1');

        if i2(15) = '0' then
          amt := to_integer(unsigned(i2));
        else
          amt := to_integer(unsigned(not i2)) + 1;  -- = |i2| for negative i2
        end if;

        if go_left then
          -- Shift left by amt
          if amt = 0 then
            res := i1;
            c   := '0';
          elsif amt >= 16 then
            res := (others => '0');
            if unsigned(i1) /= 0 then c := '1'; end if;
          else
            res := std_logic_vector(shift_left(unsigned(i1), amt));
            -- C = any of the top `amt` bits of i1 (positions 16-amt..15)
            c := '0';
            for k in 0 to 15 loop
              if k >= 16 - amt and i1(k) = '1' then c := '1'; end if;
            end loop;
          end if;
          v := i1(15) xor res(15);

        else
          -- Shift right by amt; nothing ejected from high side → C=0
          if amt = 0 then
            res := i1;
          elsif amt >= 16 then
            res := (others => '0');
          else
            res := std_logic_vector(shift_right(unsigned(i1), amt));
          end if;
          c := '0';
          v := i1(15) xor res(15);
        end if;

      -- ---------------------------------------------------------------
      -- Transfer operations (update Z, N only; C=0, V=0)
      -- ---------------------------------------------------------------
      when "1000" =>                         -- LDA: result not used from ALU
        res := i2;

      when "1001" =>                         -- STA: result not used from ALU
        res := i1;

      when "1010" =>                         -- MTA: Acc <- rX/X
        res := i2;

      when "1011" =>                         -- MTR: rX <- Acc
        res := i1;

      -- ---------------------------------------------------------------
      -- Jump operations (result is new PC; status not updated)
      -- ---------------------------------------------------------------
      when "1100" =>                         -- JRP: PC <- PC + rX/X
        res := std_logic_vector(unsigned(i1) + unsigned(i2));

      when "1101" =>                         -- JRN: PC <- PC - rX/X
        res := std_logic_vector(unsigned(i1) - unsigned(i2));

      when "1110" =>                         -- JPR: PC <- rX/X
        res := i2;

      when "1111" =>                         -- CAL: PC <- rX/X
        res := i2;

      when others =>
        res := (others => '0');

    end case;

    -- Z and N flags (all operations)
    if res = "0000000000000000" then z := '1'; else z := '0'; end if;
    n := res(15);

    -- Logical and move ops: force C=0, V=0
    if op = "0000" or op = "0001" or op = "0010" or op = "0011" or
       op = "1000" or op = "1001" or op = "1010" or op = "1011" then
      c := '0'; v := '0';
    end if;

    -- Jump ops: status flags not meaningful, leave as computed
    -- (no status_ce will be asserted for these anyway)

    o  <= res;
    st <= z & n & c & v;

  end process;
end architecture;
