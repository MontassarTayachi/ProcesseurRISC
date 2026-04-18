library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity ram is
    generic (
        ADDR_WIDTH : integer := 16;
        DATA_WIDTH : integer := 16;
        DEPTH      : integer := 256
    );
    port (
        clk   : in  std_logic;
        we    : in  std_logic;
        addr  : in  std_logic_vector(ADDR_WIDTH-1 downto 0);
        din   : in  std_logic_vector(DATA_WIDTH-1 downto 0);
        dout  : out std_logic_vector(DATA_WIDTH-1 downto 0)
    );
end ram;

architecture rtl of ram is
    type mem_array_t is array (0 to DEPTH-1) of std_logic_vector(DATA_WIDTH-1 downto 0);
    signal mem : mem_array_t := (others => (others => '0'));
begin

    -- Synchronous write
    process(clk)
    begin
        if rising_edge(clk) then
            if we = '1' then
                mem(to_integer(unsigned(addr(7 downto 0)))) <= din;
            end if;
        end if;
    end process;

    -- Asynchronous read
    dout <= mem(to_integer(unsigned(addr(7 downto 0))));

end rtl;
