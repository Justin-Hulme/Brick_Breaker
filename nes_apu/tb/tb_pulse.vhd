library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_pulse is
end entity tb_pulse;

architecture sim of tb_pulse is

    constant CLK_PERIOD : time := 40 ns;

    signal clk            : std_logic := '0';
    signal rst_l          : std_logic := '0';
    signal apu_clk_en     : std_logic := '0';
    signal q_frame_strobe : std_logic := '0';
    signal h_frame_strobe : std_logic := '0';
    signal addr_in        : unsigned(4 downto 0) := (others => '0');
    signal data_in        : std_logic_vector(7 downto 0) := (others => '0');
    signal wr_en          : std_logic := '0';
    signal chan_enable    : std_logic := '0';
    signal sample_out     : unsigned(3 downto 0);
    signal sim_done       : boolean := false;

begin

    u_dut: entity work.pulse
        generic map (
            BASE_ADDR => "00000"
        )
        port map (
            clk            => clk,
            rst_l          => rst_l,
            apu_clk_en     => apu_clk_en,
            q_frame_strobe => q_frame_strobe,
            h_frame_strobe => h_frame_strobe,
            addr_in        => addr_in,
            data_in        => data_in,
            wr_en          => wr_en,
            chan_enable    => chan_enable,
            sample_out     => sample_out
        );

    clk <= not clk after CLK_PERIOD / 2 when not sim_done else '0';

    stim: process
        variable err_cnt : integer := 0;

        procedure write_reg(reg : natural; val : std_logic_vector(7 downto 0)) is
        begin
            addr_in <= to_unsigned(reg, 5);
            data_in <= val;
            wr_en   <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            wr_en   <= '0';
        end procedure write_reg;

        procedure tick_apu(count : natural) is
        begin
            for i in 1 to count loop
                apu_clk_en <= '1';
                wait until rising_edge(clk);
                wait for 1 ns;
                apu_clk_en <= '0';
            end loop;
        end procedure tick_apu;

        procedure pulse_q is
        begin
            q_frame_strobe <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            q_frame_strobe <= '0';
        end procedure pulse_q;

        procedure pulse_h is
        begin
            h_frame_strobe <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            h_frame_strobe <= '0';
        end procedure pulse_h;

        procedure assert_sample(exp : natural; msg : string) is
        begin
            if to_integer(sample_out) /= exp then
                report "FAIL [" & msg & "]: expected " & integer'image(exp) & ", got " & integer'image(to_integer(sample_out)) severity error;
                err_cnt := err_cnt + 1;
            end if;
        end procedure assert_sample;

        type step_wave_t is array (0 to 7) of natural;
        constant EXPECTED_50_DUTY : step_wave_t := (0, 15, 15, 15, 15, 0, 0, 0);

    begin
        rst_l       <= '0';
        chan_enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert_sample(0, "Reset");
        rst_l <= '1';

        -- 1. Enable channel and verify 50% duty waveform ("01111000") at period = 9 (10 APU ticks/step)
        chan_enable <= '1';
        write_reg(0, X"BF"); -- Duty=10 (50%), halt=1, const_vol=1, vol=15
        write_reg(1, X"00"); -- Sweep off
        write_reg(2, X"09"); -- Period low = 9
        write_reg(3, X"08"); -- Length index 1 (254), Period high = 0, resets step to 0
        wait for 1 ns;

        -- timer_count starts at 0, so first apu tick reloads timer_count<=9 and advances step 0->1
        assert_sample(EXPECTED_50_DUTY(0), "Duty step 0");
        tick_apu(1);
        for s in 1 to 7 loop
            assert_sample(EXPECTED_50_DUTY(s), "Duty step " & integer'image(s));
            tick_apu(10);
        end loop;
        assert_sample(EXPECTED_50_DUTY(0), "Duty step wrap to 0");

        -- 2. Verify sweep mute when timer_period < 8
        write_reg(2, X"07");
        tick_apu(10); -- step 1 (active in duty table)
        assert_sample(0, "Mute when period < 8");

        -- 3. Verify envelope decay (q_frame_strobe)
        write_reg(0, X"80"); -- Duty=10, halt=0, const_vol=0, vol_param=0 (divider=0 -> decay every q_frame)
        write_reg(2, X"0A"); -- Period = 10
        write_reg(3, X"08"); -- Trigger envelope_start, reset step to 0
        pulse_q;             -- Loads decay_counter = 15
        while to_integer(sample_out) = 0 loop
            tick_apu(1);     -- Advance into step 1 (active high)
        end loop;
        assert_sample(15, "Envelope start");
        for i in 1 to 5 loop
            pulse_q;
        end loop;
        assert_sample(10, "Envelope decay after 5 steps");
        for i in 1 to 10 loop
            pulse_q;
        end loop;
        assert_sample(0, "Envelope decayed to 0");

        -- 4. Verify length counter countdown and $4015 disable mute
        write_reg(0, X"9F"); -- Duty=10, halt=0, const_vol=1, vol=15
        write_reg(3, X"18"); -- Index 3 => LENGTH_TABLE(3) = 2
        while to_integer(sample_out) = 0 loop
            tick_apu(1);
        end loop;
        assert_sample(15, "Length = 2 active");
        pulse_h;
        assert_sample(15, "Length = 1 active");
        pulse_h;
        assert_sample(0, "Length = 0 muted");

        -- Verify chan_enable='0' clears length_counter permanently until reloaded
        write_reg(3, X"08"); -- Length = 254
        while to_integer(sample_out) = 0 loop
            tick_apu(1);
        end loop;
        assert_sample(15, "Length reloaded = 254");
        chan_enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        chan_enable <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert_sample(0, "Cleared length_counter after chan_enable=0");

        -- 5. Verify Pulse 1 Sweep down (1's complement: 64 - 32 - 1 = 31)
        write_reg(0, X"BF"); -- Duty=10, halt=1, const_vol=1, vol=15
        write_reg(2, X"40"); -- timer_period = 64
        write_reg(3, X"08"); -- reload length, step = 0
        write_reg(1, X"89"); -- sweep_en=1, period=0, negate=1, shift=1
        pulse_h;             -- Updates timer_period to 31
        while to_integer(sample_out) = 0 loop
            tick_apu(1);     -- Drain old timer_count; lands cleanly on step 1 with timer_count=31
        end loop;
        assert_sample(15, "Sweep check step 1");
        tick_apu(32 * 4 - 1); -- Last tick of step 4 (still active = 15)
        assert_sample(15, "Sweep step 4 still active before 4*32 ticks");
        tick_apu(1);          -- Transitions into step 5 (inactive = 0)
        assert_sample(0, "Sweep changed period to 31 (step 5 reached in 4*32 ticks)");

        if err_cnt = 0 then
            report "PASS: tb_pulse completed with 0 errors." severity note;
        else
            report "FAIL: tb_pulse failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
