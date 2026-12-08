library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_noise is
end entity tb_noise;

architecture sim of tb_noise is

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

    u_dut: entity work.noise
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

        type seq93_t is array (0 to 92) of natural;
        variable seq_a : seq93_t;

    begin
        rst_l       <= '0';
        chan_enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert_sample(0, "Reset");
        rst_l <= '1';

        -- 1. Verify Mode 0 LFSR initial sequence (lfsr starts at 1 => 0, then 14x 15, then 0, then 15)
        chan_enable <= '1';
        write_reg(12, X"3F"); -- length_halt=1, const_vol=1, vol=15
        write_reg(14, X"00"); -- mode=0, period_idx=0 => NOISE_PERIOD_NTSC(0)=4 (5 APU ticks/shift)
        write_reg(15, X"08"); -- length index 1 = 254
        wait for 1 ns;

        assert_sample(0, "LFSR initial bit 0 = 1 => muted");
        tick_apu(1); -- timer_count=0 reloads 4 and shifts LFSR once
        for k in 1 to 14 loop
            assert_sample(15, "Mode 0 shift " & integer'image(k));
            tick_apu(5);
        end loop;
        assert_sample(0, "Mode 0 shift 15 (lfsr(0)=1)");
        tick_apu(5);
        assert_sample(15, "Mode 0 shift 16 (lfsr(0)=0)");

        -- 2. Verify Mode 1 (93-step periodic metallic noise) repeats every 93 shifts
        rst_l <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        rst_l <= '1';
        chan_enable <= '1';
        write_reg(12, X"3F");
        write_reg(14, X"80"); -- mode=1, period=4
        write_reg(15, X"08");

        tick_apu(1); -- first shift
        for k in 0 to 92 loop
            seq_a(k) := to_integer(sample_out);
            tick_apu(5);
        end loop;
        for k in 0 to 92 loop
            assert_sample(seq_a(k), "Mode 1 93-step repeat idx " & integer'image(k));
            tick_apu(5);
        end loop;

        -- 3. Verify envelope decay (q_frame_strobe)
        write_reg(12, X"00"); -- length_halt=0, const_vol=0, vol_param=0
        write_reg(15, X"08"); -- envelope_start=1
        pulse_q;              -- Load decay_counter <= 15 first so sample_out is non-zero when lfsr(0)=0
        while to_integer(sample_out) = 0 loop
            tick_apu(5);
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

        -- 4. Verify length counter countdown (h_frame_strobe) & $4015 disable mute
        write_reg(12, X"1F"); -- length_halt=0, const_vol=1, vol=15
        write_reg(15, X"18"); -- index 3 => LENGTH_TABLE(3) = 2
        while to_integer(sample_out) = 0 loop
            tick_apu(5);
        end loop;
        assert_sample(15, "Length = 2 active");
        pulse_h;
        assert_sample(15, "Length = 1 active");
        pulse_h;
        assert_sample(0, "Length = 0 muted");

        -- Verify chan_enable='0' clears length_count permanently
        write_reg(15, X"08"); -- length = 254
        while to_integer(sample_out) = 0 loop
            tick_apu(5);
        end loop;
        assert_sample(15, "Length reloaded = 254");
        chan_enable <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        chan_enable <= '1';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert_sample(0, "Cleared length_count after chan_enable=0");

        if err_cnt = 0 then
            report "PASS: tb_noise completed with 0 errors." severity note;
        else
            report "FAIL: tb_noise failed with " & integer'image(err_cnt) & " errors." severity failure;
        end if;

        sim_done <= true;
        wait;
    end process stim;

end architecture sim;
