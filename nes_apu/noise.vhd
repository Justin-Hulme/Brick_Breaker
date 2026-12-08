library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity noise is
    port (
        clk            : in  std_logic;
        rst_l          : in  std_logic;
        apu_clk_en     : in  std_logic;
        q_frame_strobe : in  std_logic;
        h_frame_strobe : in  std_logic;
        addr_in        : in  unsigned(4 downto 0);
        data_in        : in  std_logic_vector(7 downto 0);
        wr_en          : in  std_logic;
        chan_enable    : in  std_logic;
        sample_out     : out unsigned(3 downto 0) := (others => '0')
    );
end entity noise;

architecture arch of noise is
    type length_table_t is array (0 to 31) of natural range 0 to 255;
    constant LENGTH_TABLE : length_table_t := (
        10, 254, 20,  2, 40,  4, 80,  6, 160,  8, 60, 10, 14, 12, 26, 14,
        12,  16, 24, 18, 48, 20, 96, 22, 192, 24, 72, 26, 16, 28, 32, 30
    );

    type noise_table_t is array (0 to 15) of natural range 0 to 4095;
    constant NOISE_PERIOD_NTSC : noise_table_t := (
        4, 8, 16, 32, 64, 96, 128, 160, 202, 254, 380, 508, 762, 1016, 2034, 4068
    );

    -- noise envelope settings ($400C)
    signal length_halt : std_logic := '0';
    signal constant_volume : std_logic := '0';
    signal volume_param : unsigned(3 downto 0) := (others => '0');

    -- noise mode and period ($400E)
    signal mode : std_logic := '0';
    signal noise_period_idx : natural range 0 to 15 := 0;

    -- length counter load value ($400F)
    signal length_count : unsigned(7 downto 0) := (others => '0'); 

    signal envelope_start : std_logic := '0';
    signal timer_count : unsigned(11 downto 0) := (others => '0');
    signal envelope_divider : unsigned(3 downto 0) := (others => '0');
    signal decay_counter : unsigned(3 downto 0) := (others => '0');
    
    signal lfsr : unsigned(14 downto 0) := "000000000000001";
begin

    process (chan_enable, length_count, lfsr, volume_param, constant_volume, decay_counter)
    begin
        if chan_enable = '0' or length_count = 0 or lfsr(0) = '1' then
            sample_out <= (others => '0');
        else
            if constant_volume = '1' then
                sample_out <= volume_param;
            else
                sample_out <= decay_counter;
            end if;
        end if;
    end process;

    process (clk, rst_l)
        variable length_table_idx : natural;
        variable tap : std_logic;
        variable feedback : std_logic;
    begin
        if rst_l = '0' then
            length_halt <= '0';
            constant_volume <= '0';
            volume_param <= (others => '0');
            mode <= '0';
            noise_period_idx <= 0;
            length_count <= (others => '0');
            envelope_start <= '0';
            timer_count <= (others => '0');
            envelope_divider <= (others => '0');
            decay_counter <= (others => '0');
            lfsr <= "000000000000001";
        elsif rising_edge(clk) then
            if wr_en = '1' and addr_in = 12 then
                length_halt <= data_in(5);
                constant_volume <= data_in(4);
                volume_param <= unsigned(data_in(3 downto 0));
            elsif wr_en = '1' and addr_in = 14 then
                mode <= data_in(7);
                noise_period_idx <= to_integer(unsigned(data_in(3 downto 0)));
            elsif wr_en = '1' and addr_in = 15 then
                if chan_enable = '1' then
                    length_table_idx := to_integer(unsigned(data_in(7 downto 3)));
                    length_count <= to_unsigned(LENGTH_TABLE(length_table_idx), 8);
                end if;

                envelope_start <= '1';
            end if;

            if chan_enable = '0' then
                length_count <= (others => '0');
            end if;

            if apu_clk_en = '1' then
                if timer_count = 0 then
                    timer_count <= to_unsigned(NOISE_PERIOD_NTSC(noise_period_idx), 12);

                    if mode = '1' then
                        tap := lfsr(6);
                    else
                        tap := lfsr(1);
                    end if;

                    feedback := lfsr(0) xor tap;

                    lfsr <= feedback & lfsr(14 downto 1);
                else
                    timer_count <= timer_count - 1;
                end if;
            end if;

            if q_frame_strobe = '1' then
                if envelope_start = '1' then
                    envelope_start <= '0';
                    decay_counter <= X"F";
                    envelope_divider <= volume_param;
                else
                    if envelope_divider = 0 then
                        envelope_divider <= volume_param;
                        if decay_counter > 0 then
                            decay_counter <= decay_counter - 1;
                        elsif length_halt = '1' then
                            decay_counter <= X"F";
                        end if;
                    else
                        envelope_divider <= envelope_divider - 1;
                    end if;
                end if;
            end if;

            if h_frame_strobe = '1' then
                if length_halt = '0' and length_count > 0 then
                    length_count <= length_count - 1;
                end if;
            end if;
        end if;
    end process;
end architecture arch;
