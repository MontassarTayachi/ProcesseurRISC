library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity alu is
    port (
        op      : in  std_logic_vector(3 downto 0);   -- opcode
        a       : in  std_logic_vector(15 downto 0);   -- operand 1 (acc)
        b       : in  std_logic_vector(15 downto 0);   -- operand 2
        result  : out std_logic_vector(15 downto 0);
        flags   : out std_logic_vector(3 downto 0)     -- Z, N, C, V
    );
end alu;

architecture rtl of alu is
    signal res_i   : std_logic_vector(15 downto 0);
    signal z_flag  : std_logic;
    signal n_flag  : std_logic;
    signal c_flag  : std_logic;
    signal v_flag  : std_logic;
    signal add_ext : std_logic_vector(16 downto 0);
    signal sub_ext : std_logic_vector(16 downto 0);
begin

    process(op, a, b)
        variable shift_amt : integer;
        variable temp      : std_logic_vector(15 downto 0);
        variable carry_out : std_logic;
        variable overflow  : std_logic;
    begin
        carry_out := '0';
        overflow  := '0';
        shift_amt := to_integer(unsigned(b(3 downto 0)));  -- shift amount from low 4 bits

        case op is
            -- AND
            when "0000" =>
                res_i <= a and b;
            -- OR
            when "0001" =>
                res_i <= a or b;
            -- XOR
            when "0010" =>
                res_i <= a xor b;
            -- NOT
            when "0011" =>
                res_i <= not a;
            -- ADD
            when "0100" =>
                add_ext <= std_logic_vector(unsigned('0' & a) + unsigned('0' & b));
                res_i   <= add_ext(15 downto 0);
                carry_out := add_ext(16);
                -- Overflow: same sign inputs, different sign result
                if (a(15) = b(15)) and (add_ext(15) /= a(15)) then
                    overflow := '1';
                end if;
            -- SUB
            when "0101" =>
                sub_ext <= std_logic_vector(unsigned('0' & a) - unsigned('0' & b));
                res_i   <= sub_ext(15 downto 0);
                carry_out := sub_ext(16);  -- borrow
                -- Overflow: different sign operands, result sign /= a sign
                if (a(15) /= b(15)) and (sub_ext(15) /= a(15)) then
                    overflow := '1';
                end if;
            -- LSL (logical shift left)
            when "0110" =>
                temp := a;
                carry_out := '0';
                for i in 1 to 15 loop
                    if i <= shift_amt then
                        carry_out := carry_out or temp(15);
                        temp := temp(14 downto 0) & '0';
                    end if;
                end loop;
                res_i <= temp;
                -- Overflow if sign changed
                if a(15) /= temp(15) then
                    overflow := '1';
                end if;
            -- LSR (logical shift right)
            when "0111" =>
                temp := a;
                carry_out := '0';
                for i in 1 to 15 loop
                    if i <= shift_amt then
                        carry_out := carry_out or temp(0);
                        temp := '0' & temp(15 downto 1);
                    end if;
                end loop;
                res_i <= temp;
                if a(15) /= temp(15) then
                    overflow := '1';
                end if;
            -- MTA (move to acc): pass b through
            when "1000" =>
                res_i <= b;
            -- MTR (move to register): pass b through
            when "1001" =>
                res_i <= b;
            -- MFA (move from acc): pass a through
            when "1010" =>
                res_i <= a;
            -- LDR (load): pass b (address) through
            when "1011" =>
                res_i <= b;
            -- STR (store): pass b (address) through
            when "1100" =>
                res_i <= b;
            -- CAL (call): pass b (target address) through
            when "1101" =>
                res_i <= b;
            -- RET
            when "1110" =>
                res_i <= a;  -- will be overridden by control unit
            -- STP (stop)
            when "1111" =>
                res_i <= (others => '0');
            when others =>
                res_i <= (others => '0');
        end case;

        -- Flags
        z_flag <= '1' when res_i = x"0000" else '0';
        n_flag <= res_i(15);
        c_flag <= carry_out;
        v_flag <= overflow;
    end process;

    result <= res_i;
    flags  <= z_flag & n_flag & c_flag & v_flag;  -- bits 3:Z, 2:N, 1:C, 0:V

end rtl;
