library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pulse is
    generic (
        BASE_ADDR : unsigned(4 downto 0)
    );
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
end entity pulse;

architecture arch of pulse is

    type length_table_t is array (0 to 31) of natural range 0 to 255;
    constant LENGTH_TABLE : length_table_t := (
        10, 254, 20,  2, 40,  4, 80,  6, 160,  8, 60, 10, 14, 12, 26, 14,
        12,  16, 24, 18, 48, 20, 96, 22, 192, 24, 72, 26, 16, 28, 32, 30
    );

    type duty_lut_t is array (0 to 3) of std_logic_vector(0 to 7);
    constant DUTY_TABLE : duty_lut_t := (
        "01000000", "01100000", "01111000", "10011111"
    );

    -- pulse settings ($4000 / $4004)
    signal duty             : unsigned(1 downto 0)  := (others => '0');
    signal length_halt      : std_logic             := '0';
    signal constant_volume  : std_logic             := '0';
    signal volume_param     : unsigned(3 downto 0)  := (others => '0');

    -- sweep control ($4001 / $4005)
    signal sweep_en         : std_logic             := '0';
    signal sweep_period     : unsigned(2 downto 0)  := (others => '0');
    signal sweep_negate     : std_logic             := '0';
    signal sweep_shift      : unsigned(2 downto 0)  := (others => '0');

    -- timer period lower ($4002 / $4006) upper lower ($4003 / $4007)
    signal timer_period     : unsigned(10 downto 0) := (others => '0');

    -- length counter ($4003 / $4007)
    signal length_counter   : unsigned(7 downto 0)  := (others => '0');

    signal sweep_reload     : std_logic             := '0';
    signal envelope_start   : std_logic             := '0';

    signal sequencer_step   : unsigned(2 downto 0)  := (others => '0');
    signal timer_count      : unsigned(10 downto 0) := (others => '0');

    signal decay_counter    : unsigned(3 downto 0)  := (others => '0');
    signal envelope_divider : unsigned(3 downto 0)  := (others => '0');

    signal sweep_target     : signed(12 downto 0)   := (others => '0');
    signal is_sweep_muted   : std_logic             := '0';
    signal sweep_divider    : unsigned(2 downto 0)  := (others => '0');

    signal wr_reg0          : std_logic             := '0';
    signal wr_reg1          : std_logic             := '0';
    signal wr_reg2          : std_logic             := '0';
    signal wr_reg3          : std_logic             := '0';

begin

    wr_reg0 <= '1' when wr_en = '1' and addr_in = BASE_ADDR     else '0';
    wr_reg1 <= '1' when wr_en = '1' and addr_in = BASE_ADDR + 1 else '0';
    wr_reg2 <= '1' when wr_en = '1' and addr_in = BASE_ADDR + 2 else '0';
    wr_reg3 <= '1' when wr_en = '1' and addr_in = BASE_ADDR + 3 else '0';

    sample_out_proc: process(chan_enable, length_counter, is_sweep_muted, duty, sequencer_step, constant_volume, volume_param, decay_counter)
    begin
        if chan_enable = '0' then
            sample_out <= (others => '0');
        elsif length_counter = 0 then
            sample_out <= (others => '0');
        elsif is_sweep_muted = '1' then
            sample_out <= (others => '0');
        elsif DUTY_TABLE(to_integer(duty))(to_integer(sequencer_step)) = '0' then
            sample_out <= (others => '0');
        else
            if constant_volume = '1' then
                sample_out <= volume_param;
            else
                sample_out <= decay_counter;
            end if;
        end if;
    end process sample_out_proc;

    sweep_target_proc: process(sweep_negate, timer_period, sweep_shift)
        variable tp    : signed(12 downto 0);
        variable delta : signed(12 downto 0);
    begin
        tp    := signed(resize(timer_period, 13));
        delta := signed(resize(shift_right(timer_period, to_integer(sweep_shift)), 13));

        if sweep_negate = '1' then
            if BASE_ADDR = 0 then
                sweep_target <= tp - delta - 1;
            else
                sweep_target <= tp - delta;
            end if;
        else
            sweep_target <= tp + delta;
        end if;
    end process sweep_target_proc;

    sweep_mute_proc: process(timer_period, sweep_negate, sweep_target)
    begin
        if timer_period < 8 then
            is_sweep_muted <= '1';
        elsif sweep_negate = '0' and sweep_target > 2047 then
            is_sweep_muted <= '1';
        else
            is_sweep_muted <= '0';
        end if;
    end process sweep_mute_proc;

    ctrl_regs_proc: process(clk, rst_l)
    begin
        if rst_l = '0' then
            duty            <= (others => '0');
            length_halt     <= '0';
            constant_volume <= '0';
            volume_param    <= (others => '0');
            sweep_en        <= '0';
            sweep_period    <= (others => '0');
            sweep_negate    <= '0';
            sweep_shift     <= (others => '0');
        elsif rising_edge(clk) then
            if wr_reg0 = '1' then
                duty            <= unsigned(data_in(7 downto 6));
                length_halt     <= data_in(5);
                constant_volume <= data_in(4);
                volume_param    <= unsigned(data_in(3 downto 0));
            elsif wr_reg1 = '1' then
                sweep_en        <= data_in(7);
                sweep_period    <= unsigned(data_in(6 downto 4));
                sweep_negate    <= data_in(3);
                sweep_shift     <= unsigned(data_in(2 downto 0));
            end if;
        end if;
    end process ctrl_regs_proc;

    timer_proc: process(clk, rst_l)
    begin
        if rst_l = '0' then
            timer_count    <= (others => '0');
            sequencer_step <= (others => '0');
        elsif rising_edge(clk) then
            if wr_reg3 = '1' then
                sequencer_step <= (others => '0');
            end if;

            if apu_clk_en = '1' then
                if timer_count = 0 then
                    timer_count    <= timer_period;
                    sequencer_step <= sequencer_step + 1;
                else
                    timer_count <= timer_count - 1;
                end if;
            end if;
        end if;
    end process timer_proc;

    envelope_proc: process(clk, rst_l)
    begin
        if rst_l = '0' then
            envelope_start   <= '0';
            decay_counter    <= (others => '0');
            envelope_divider <= (others => '0');
        elsif rising_edge(clk) then
            if wr_reg3 = '1' then
                envelope_start <= '1';
            end if;

            if q_frame_strobe = '1' then
                if envelope_start = '1' then
                    envelope_start   <= '0';
                    decay_counter    <= "1111";
                    envelope_divider <= volume_param;
                else
                    if envelope_divider = 0 then
                        envelope_divider <= volume_param;

                        if decay_counter > 0 then
                            decay_counter <= decay_counter - 1;
                        elsif length_halt = '1' then
                            decay_counter <= "1111";
                        end if;
                    else
                        envelope_divider <= envelope_divider - 1;
                    end if;
                end if;
            end if;
        end if;
    end process envelope_proc;

    length_proc: process(clk, rst_l)
    begin
        if rst_l = '0' then
            length_counter <= (others => '0');
        elsif rising_edge(clk) then
            if wr_reg3 = '1' and chan_enable = '1' then
                length_counter <= to_unsigned(LENGTH_TABLE(to_integer(unsigned(data_in(7 downto 3)))), 8);
            end if;

            if h_frame_strobe = '1' then
                if length_halt = '0' and length_counter > 0 then
                    length_counter <= length_counter - 1;
                end if;
            end if;

            if chan_enable = '0' then
                length_counter <= (others => '0');
            end if;
        end if;
    end process length_proc;

    sweep_proc: process(clk, rst_l)
    begin
        if rst_l = '0' then
            timer_period  <= (others => '0');
            sweep_divider <= (others => '0');
            sweep_reload  <= '0';
        elsif rising_edge(clk) then
            if wr_reg1 = '1' then
                sweep_reload <= '1';
            elsif wr_reg2 = '1' then
                timer_period(7 downto 0) <= unsigned(data_in);
            elsif wr_reg3 = '1' then
                timer_period(10 downto 8) <= unsigned(data_in(2 downto 0));
            end if;

            if h_frame_strobe = '1' then
                if sweep_divider = 0 and sweep_en = '1' and sweep_shift > 0 then
                    if is_sweep_muted = '0' and sweep_target >= 0 then
                        timer_period <= unsigned(sweep_target(10 downto 0));
                    end if;
                end if;

                if sweep_divider = 0 or sweep_reload = '1' then
                    sweep_divider <= sweep_period;
                    sweep_reload  <= '0';
                else
                    sweep_divider <= sweep_divider - 1;
                end if;
            end if;
        end if;
    end process sweep_proc;

end architecture arch;
