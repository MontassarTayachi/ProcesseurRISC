library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity processeur is
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        state_out : out std_logic_vector(2 downto 0);
        acc_dbg   : out std_logic_vector(15 downto 0);
        pc_dbg    : out std_logic_vector(15 downto 0)
    );
end processeur;

architecture rtl of processeur is

    -- FSM states
    type state_t is (FETCH1, FETCH2, DECODE, EXEC, STORE);
    signal state_r : state_t;

    -- Instruction register
    signal instr_word : std_logic_vector(15 downto 0);

    -- Register bank: 64 x 16 bits
    type reg_array_t is array (0 to 63) of std_logic_vector(15 downto 0);
    signal regs : reg_array_t;

    -- Status flags: Z(3), N(2), C(1), V(0)
    signal status : std_logic_vector(3 downto 0);

    -- Pipeline registers
    signal op1_reg, op2_reg : std_logic_vector(15 downto 0);
    signal alu_res_reg      : std_logic_vector(15 downto 0);

    -- RAM (256 x 16 bits)
    type mem_array_t is array (0 to 255) of std_logic_vector(15 downto 0);
    -- Test program:
    -- @0: MTAT 5   (0x1845)  Acc = 5
    -- @1: ADDTS 3  (0x14C3)  Acc = 8
    -- @2: SUBTS 2  (0x15C2)  Acc = 6
    -- @3: STPT     (0x1F00)  Halt
    signal mem : mem_array_t := (
        0 => x"1845",
        1 => x"14C3",
        2 => x"15C2",
        3 => x"1F00",
        others => (others => '0')
    );

    -- Internal signals
    signal alu_result  : std_logic_vector(15 downto 0);
    signal alu_flags   : std_logic_vector(3 downto 0);
    signal cond_ok     : std_logic;
    signal ram_dout    : std_logic_vector(15 downto 0);
    signal pc_plus1    : std_logic_vector(15 downto 0);

    -- Instruction field aliases (only usable after instr_word is loaded)
    signal i_cond   : std_logic_vector(3 downto 0);
    signal i_op     : std_logic_vector(3 downto 0);
    signal i_updt   : std_logic;
    signal i_imm    : std_logic;
    signal i_val    : std_logic_vector(5 downto 0);

begin

    -- Instruction field extraction
    i_cond <= instr_word(15 downto 12);
    i_op   <= instr_word(11 downto 8);
    i_updt <= instr_word(7);
    i_imm  <= instr_word(6);
    i_val  <= instr_word(5 downto 0);

    -- PC + 1
    pc_plus1 <= std_logic_vector(unsigned(regs(63)) + 1);

    -- Asynchronous RAM read
    -- During FETCH: read at PC address; during STORE/EXEC for LDR: read at alu_res_reg address
    ram_dout <= mem(to_integer(unsigned(regs(63)(7 downto 0)))) when (state_r = FETCH1 or state_r = FETCH2)
                else mem(to_integer(unsigned(alu_res_reg(7 downto 0))));

    -- Condition evaluation
    process(i_cond, status)
        variable z, n, c, v : std_logic;
    begin
        z := status(3); n := status(2); c := status(1); v := status(0);
        case i_cond is
            when "0001" => cond_ok <= '1';                      -- True
            when "0010" => cond_ok <= z;                         -- Zero
            when "0011" => cond_ok <= not z;                     -- Not Zero
            when "0100" => cond_ok <= (not z) and (not n);       -- Positive
            when "0101" => cond_ok <= n;                         -- Negative
            when "0110" => cond_ok <= c;                         -- Carry
            when "0111" => cond_ok <= not c;                     -- No Carry
            when "1000" => cond_ok <= v;                         -- Overflow
            when "1001" => cond_ok <= not v;                     -- No Overflow
            when others => cond_ok <= '0';                       -- False/Never
        end case;
    end process;

    -- ALU (combinational)
    process(i_op, op1_reg, op2_reg)
        variable res   : std_logic_vector(15 downto 0);
        variable ext   : std_logic_vector(16 downto 0);
        variable z_f, n_f, c_f, v_f : std_logic;
        variable temp  : std_logic_vector(15 downto 0);
        variable shamt : integer;
    begin
        res := (others => '0');
        z_f := '0'; n_f := '0'; c_f := '0'; v_f := '0';
        ext := (others => '0');
        shamt := to_integer(unsigned(op2_reg(3 downto 0)));

        case i_op is
            when "0000" => res := op1_reg and op2_reg;           -- AND
            when "0001" => res := op1_reg or op2_reg;            -- OR
            when "0010" => res := op1_reg xor op2_reg;           -- XOR
            when "0011" => res := not op1_reg;                   -- NOT
            when "0100" =>                                       -- ADD
                ext := std_logic_vector(unsigned('0' & op1_reg) + unsigned('0' & op2_reg));
                res := ext(15 downto 0);
                c_f := ext(16);
                if (op1_reg(15) = op2_reg(15)) and (res(15) /= op1_reg(15)) then
                    v_f := '1';
                end if;
            when "0101" =>                                       -- SUB
                ext := std_logic_vector(unsigned('0' & op1_reg) - unsigned('0' & op2_reg));
                res := ext(15 downto 0);
                c_f := ext(16);
                if (op1_reg(15) /= op2_reg(15)) and (res(15) /= op1_reg(15)) then
                    v_f := '1';
                end if;
            when "0110" =>                                       -- LSL
                temp := op1_reg;
                for i in 1 to 15 loop
                    if i <= shamt then
                        c_f := c_f or temp(15);
                        temp := temp(14 downto 0) & '0';
                    end if;
                end loop;
                res := temp;
                if op1_reg(15) /= temp(15) then v_f := '1'; end if;
            when "0111" =>                                       -- LSR
                temp := op1_reg;
                for i in 1 to 15 loop
                    if i <= shamt then
                        c_f := c_f or temp(0);
                        temp := '0' & temp(15 downto 1);
                    end if;
                end loop;
                res := temp;
                if op1_reg(15) /= temp(15) then v_f := '1'; end if;
            when "1000" => res := op2_reg;                       -- MTA
            when "1001" => res := op2_reg;                       -- MTR
            when "1010" => res := op1_reg;                       -- MFA
            when "1011" => res := op2_reg;                       -- LDR (address)
            when "1100" => res := op2_reg;                       -- STR (address)
            when "1101" => res := op2_reg;                       -- CAL (target)
            when "1110" => res := op1_reg;                       -- RET (RPC)
            when others => res := (others => '0');               -- STP
        end case;

        if res = x"0000" then z_f := '1'; end if;
        n_f := res(15);

        -- Logic ops: only update Z, N (clear C, V)
        if i_op(3 downto 2) = "00" then
            c_f := '0'; v_f := '0';
        end if;

        alu_result <= res;
        alu_flags  <= z_f & n_f & c_f & v_f;
    end process;

    -- Main FSM process
    process(clk, reset)
    begin
        if reset = '1' then
            state_r     <= FETCH1;
            instr_word  <= (others => '0');
            status      <= (others => '0');
            op1_reg     <= (others => '0');
            op2_reg     <= (others => '0');
            alu_res_reg <= (others => '0');
            for i in 0 to 63 loop
                regs(i) <= (others => '0');
            end loop;

        elsif rising_edge(clk) then
            case state_r is

                when FETCH1 =>
                    state_r <= FETCH2;

                when FETCH2 =>
                    instr_word <= ram_dout;
                    state_r <= DECODE;

                when DECODE =>
                    -- op1: RPC for RET, else Acc
                    if instr_word(11 downto 8) = "1110" then
                        op1_reg <= regs(62);
                    else
                        op1_reg <= regs(0);
                    end if;
                    -- op2: immediate or register
                    if instr_word(6) = '1' then
                        op2_reg <= "0000000000" & instr_word(5 downto 0);
                    else
                        op2_reg <= regs(to_integer(unsigned(instr_word(5 downto 0))));
                    end if;
                    state_r <= EXEC;

                when EXEC =>
                    alu_res_reg <= alu_result;

                    -- Update flags
                    if i_updt = '1' and cond_ok = '1' then
                        status <= alu_flags;
                    end if;

                    -- PC = PC + 1
                    regs(63) <= pc_plus1;

                    -- CAL: RPC = PC + 1
                    if cond_ok = '1' and i_op = "1101" then
                        regs(62) <= pc_plus1;
                    end if;

                    -- STR: write acc to mem[alu_result]
                    if cond_ok = '1' and i_op = "1100" then
                        mem(to_integer(unsigned(alu_result(7 downto 0)))) <= regs(0);
                    end if;

                    state_r <= STORE;

                when STORE =>
                    if cond_ok = '1' then
                        case i_op is
                            when "0000" | "0001" | "0010" | "0011" |
                                 "0100" | "0101" | "0110" | "0111" |
                                 "1000" =>
                                regs(0) <= alu_res_reg;  -- result -> Acc

                            when "1001" | "1010" =>
                                regs(to_integer(unsigned(i_val))) <= alu_res_reg;  -- result -> Rx

                            when "1011" =>
                                regs(0) <= ram_dout;  -- LDR: RAM[addr] -> Acc

                            when "1101" | "1110" =>
                                regs(63) <= alu_res_reg;  -- CAL/RET: target -> PC

                            when others =>
                                null;  -- STR, STP: nothing
                        end case;
                    end if;

                    if i_op = "1111" and cond_ok = '1' then
                        state_r <= STORE;  -- Halt
                    else
                        state_r <= FETCH1;
                    end if;

            end case;
        end if;
    end process;

    -- State output
    with state_r select state_out <=
        "000" when FETCH1,
        "001" when FETCH2,
        "010" when DECODE,
        "011" when EXEC,
        "100" when STORE,
        "000" when others;

    acc_dbg <= regs(0);
    pc_dbg  <= regs(63);

end rtl;
