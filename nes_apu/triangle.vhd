library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity triangle is
    port (
        clk            : in  std_logic;
        rst_l          : in  std_logic;
        cpu_clk_en     : in  std_logic;
        q_frame_strobe : in  std_logic;
        h_frame_strobe : in  std_logic;
        addr_in        : in  unsigned(4 downto 0);
        data_in        : in  std_logic_vector(7 downto 0);
        wr_en          : in  std_logic;
        chan_enable    : in  std_logic;
        sample_out     : out unsigned(3 downto 0) := (others => '0')
    );
end entity triangle;

architecture arch of triangle is
    type length_table_t is array (0 to 31) of unsigned(7 downto 0);
    constant LENGTH_TABLE : length_table_t := (
        X"0A", X"FE", X"14", X"02", X"28", X"04", X"50", X"06", X"A0", X"08", X"3C", X"0A", X"0E", X"0C", X"1A", X"0E",
        X"0C", X"10", X"18", X"12", X"30", X"14", X"60", X"16", X"C0", X"18", X"48", X"1A", X"10", X"1C", X"20", X"1E"
    );

    type triangle_lut_t is array (0 to 31) of unsigned(3 downto 0);
    constant TRIANGLE_SEQUENCE : triangle_lut_t := (
        X"F", X"E", X"D", X"C", X"B", X"A", X"9", X"8", X"7", X"6", X"5", X"4", X"3", X"2", X"1", X"0",
        X"0", X"1", X"2", X"3", X"4", X"5", X"6", X"7", X"8", X"9", X"A", X"B", X"C", X"D", X"E", X"F"
    );

    -- linear counter ($4008)
    signal control_flag       : std_logic            := '0';
    signal linear_reload_val  : unsigned(6 downto 0) := (others => '0');
    signal linear_reload_flag : std_logic            := '0';
    signal linear_counter     : unsigned(6 downto 0) := (others => '0');

    -- timer and length ($400A and $4008)
    signal timer_period   : unsigned(10 downto 0) := (others => '0');
    signal timer_count    : unsigned(10 downto 0) := (others => '0');
    signal sequencer_step : unsigned(4 downto 0)  := to_unsigned(15, 5);
    signal length_count   : unsigned(7 downto 0)  := (others => '0');
begin
    process (chan_enable, length_count, linear_counter, timer_period, sequencer_step)
    begin
        if chan_enable = '0' or length_count = 0 or linear_counter = 0 or timer_period < 2 then
            sample_out <= (others => '0');
        else 
            sample_out <= TRIANGLE_SEQUENCE(to_integer(sequencer_step));
        end if;
    end process;

    process (clk, rst_l)
    begin
        if rst_l = '0' then
            control_flag       <= '0';
            linear_reload_val  <= (others => '0');
            linear_reload_flag <= '0';
            linear_counter     <= (others => '0');
            timer_period       <= (others => '0');
            timer_count        <= (others => '0');
            sequencer_step     <= to_unsigned(15, 5);
            length_count       <= (others => '0');
        elsif rising_edge(clk) then
            if wr_en = '1' and addr_in = 8 then
                control_flag <= data_in(7);
                linear_reload_val <= unsigned(data_in(6 downto 0));
            end if;

            if wr_en = '1' and addr_in = 10 then
                timer_period(7 downto 0) <= unsigned(data_in);
            end if;

            if wr_en = '1' and addr_in = 11 then
                timer_period(10 downto 8) <= unsigned(data_in(2 downto 0));
                
                if chan_enable = '1' then
                    length_count <= LENGTH_TABLE(to_integer(unsigned(data_in(7 downto 3))));
                end if;
                
                linear_reload_flag <= '1';
            end if;

            if cpu_clk_en = '1' then
                if timer_count = 0 then
                    timer_count <= timer_period;

                    if length_count > 0 and linear_counter > 0 and timer_period >= 2 then
                        sequencer_step <= sequencer_step + 1;
                    end if;
                else
                    timer_count <= timer_count - 1;
                end if;
            end if;

            if q_frame_strobe = '1' then
                if linear_reload_flag = '1' then
                    linear_counter <= linear_reload_val;
                elsif linear_counter > 0 then
                    linear_counter <= linear_counter - 1;
                end if;

                if control_flag = '0' then
                    linear_reload_flag <= '0';
                end if;
            end if;

            if h_frame_strobe = '1' then
                if control_flag = '0' and length_count > 0 then
                    length_count <= length_count - 1;
                end if;
            end if;

            if chan_enable = '0' then
                length_count <= (others => '0');
            end if;
        end if;
    end process;
end architecture arch;
