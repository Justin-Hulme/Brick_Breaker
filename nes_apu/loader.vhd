library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity loader is
    port (
        clk      : in  std_logic;
        rst_l    : in  std_logic;
        addr_out : out unsigned(4 downto 0);
        data_out : out std_logic_vector(7 downto 0);
        wr_en    : out std_logic
    );
end entity loader;

architecture arch of loader is

    component apu_rom is
        port (
            address : in  std_logic_vector(13 downto 0);
            clock   : in  std_logic := '1';
            q       : out std_logic_vector(15 downto 0)
        );
    end component apu_rom;

    constant CYCLES_PER_FRAME : natural := 419583;

    type state_type_t is (FETCH, WAIT_ROM, EXECUTE, DELAY);
    signal current_state,         next_state         : state_type_t;

    signal current_address,       next_address       : unsigned(13 downto 0)               := (others => '0');
    signal current_60_hz_counter, next_60_hz_counter : natural range 0 to CYCLES_PER_FRAME := 0;
    signal current_wait_counter,  next_wait_counter  : unsigned(14 downto 0)               := (others => '0');
    signal current_wr_en,         next_wr_en         : std_logic                           := '0';

    signal q : std_logic_vector(15 downto 0);

begin

    wr_en    <= current_wr_en;
    addr_out <= unsigned(q(12 downto 8));
    data_out <= q(7 downto 0);

    u_apu_rom: apu_rom
        port map (
            address => std_logic_vector(current_address),
            clock   => clk,
            q       => q
        );

    -- Sequential State Register
    future_to_current: process(clk, rst_l)
    begin
        if rst_l = '0' then
            current_state         <= FETCH;
            current_address       <= (others => '0');
            current_wait_counter  <= (others => '0');
            current_60_hz_counter <= 0;
            current_wr_en         <= '0';
        elsif rising_edge(clk) then
            current_state         <= next_state;
            current_address       <= next_address;
            current_wait_counter  <= next_wait_counter;
            current_60_hz_counter <= next_60_hz_counter;
            current_wr_en         <= next_wr_en;
        end if;
    end process future_to_current;

    -- Combinational Next-State Logic
    current_to_future: process(current_address, current_wait_counter, current_state, current_60_hz_counter, q)
    begin
        next_wr_en         <= '0';
        next_wait_counter  <= current_wait_counter;
        next_60_hz_counter <= current_60_hz_counter;
        next_address       <= current_address;
        next_state         <= current_state;

        case current_state is 
            when FETCH =>
                next_state <= WAIT_ROM;

            when WAIT_ROM =>
                next_state <= EXECUTE;

            when EXECUTE => 
                if q = X"FFFF" then
                    -- Loop back to song beginning
                    next_address <= (others => '0');
                    next_state   <= FETCH;

                elsif q(15) = '1' then
                    -- WAIT command: Latch frame duration
                    next_wait_counter <= unsigned(q(14 downto 0));
                    next_state        <= DELAY;

                else
                    -- WRITE command: Send write pulse and advance address
                    next_wr_en   <= '1';
                    next_address <= current_address + 1;
                    next_state   <= FETCH;
                end if;

            when DELAY =>
                if current_wait_counter > 0 then
                    if current_60_hz_counter < CYCLES_PER_FRAME - 1 then
                        next_60_hz_counter <= current_60_hz_counter + 1;
                    else
                        next_wait_counter  <= current_wait_counter - 1;
                        next_60_hz_counter <= 0;
                    end if;
                else
                    next_wait_counter  <= (others => '0');
                    next_60_hz_counter <= 0;
                    next_address       <= current_address + 1;
                    next_state         <= FETCH;
                end if;

            when others =>
                next_wr_en         <= '0';
                next_wait_counter  <= (others => '0');
                next_60_hz_counter <= 0;
                next_address       <= (others => '0');
                next_state         <= FETCH;

        end case;
    end process current_to_future;

end architecture arch;
